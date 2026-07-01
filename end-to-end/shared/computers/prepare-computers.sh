#!/usr/bin/env bash
#
# (c) Copyright 2026 Swiss Post Ltd.
#

set -o errexit

DIR=''
DATASET='Post_E2E_DEV'

# Import utils.sh in a way that it works independently of the filesystem and the shell.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd | sed -E 's|(.*?/end-to-end).*|\1/shared/utils.sh|')"

# Rewrite the env var path to be compatible with the script.
EVOTING_COMPUTERS_HOME=$(buildOsPathToScriptPath "$EVOTING_COMPUTERS_HOME")
EVOTING_HOME=$(buildOsPathToScriptPath "$EVOTING_HOME")
DATA_INTEGRATION_SERVICE_HOME=$(buildOsPathToScriptPath "$DATA_INTEGRATION_SERVICE_HOME")
VERIFIER_HOME=$(buildOsPathToScriptPath "$VERIFIER_HOME")
EVOTING_INFRASTRUCTURE_HOME=$(buildOsPathToScriptPath "$EVOTING_INFRASTRUCTURE_HOME")
EVOTING_TESTDATA_HOME=$(buildOsPathToScriptPath "$EVOTING_HOME/evoting-dependencies/target/test-classes/testdata")
DIS_TESTDATA_HOME=$(buildOsPathToScriptPath "$DATA_INTEGRATION_SERVICE_HOME/target/test-classes/testdata")

if [[ "$(uname -s)" == "Darwin" ]]; then
  info "Ensure critical directories exist for environment variable on OSX."
  mkdir -p "$EVOTING_COMPUTERS_HOME"
fi

check_mandatory_options() {

  if [ -z "$DIR" ]; then
      error "Either the --path [DIRECTORY] option is expected or the EVOTING_COMPUTERS_HOME environment variable is required. See --help for more information."
      exit 1
  fi

  if [ -z "$EVOTING_HOME" ]; then
      error "EVOTING_HOME environment variable is required. See --help for more information."
      exit 1
  fi

  if [ -z "$DATA_INTEGRATION_SERVICE_HOME" ]; then
      error "DATA_INTEGRATION_SERVICE_HOME environment variable is required. See --help for more information."
      exit 1
  fi

  if [ -z "$VERIFIER_HOME" ]; then
      error "VERIFIER_HOME environment variable is required. See --help for more information."
      exit 1
  fi

  if [ -z "$EVOTING_INFRASTRUCTURE_HOME" ]; then
      error "EVOTING_INFRASTRUCTURE_HOME environment variable is required. See --help for more information."
      exit 1
  fi
}

# Function to prompt the user for which dataset to use. Datasets are discovered dynamically as the intersection of the election-events folders
# available in DIS_TESTDATA_HOME and EVOTING_TESTDATA_HOME. Datasets present in only one of the two are reported as a warning and are not selectable.
prompt_for_dataset() {
    local evoting_election_events="$EVOTING_TESTDATA_HOME/election-events"
    local dis_election_events="$DIS_TESTDATA_HOME/election-events"

    if [ ! -d "$evoting_election_events" ]; then
        error "e-voting election-events directory not found: $evoting_election_events"
        exit 1
    fi
    if [ ! -d "$dis_election_events" ]; then
        error "DIS election-events directory not found: $dis_election_events"
        exit 1
    fi

    local evoting_only dis_only common evoting_sorted dis_sorted
    evoting_sorted=$(ls -1 "$evoting_election_events" | sort)
    dis_sorted=$(ls -1 "$dis_election_events" | sort)
    evoting_only=$(comm -23 <(echo "$evoting_sorted") <(echo "$dis_sorted"))
    dis_only=$(comm -13 <(echo "$evoting_sorted") <(echo "$dis_sorted"))
    common=$(comm -12 <(echo "$evoting_sorted") <(echo "$dis_sorted"))

    if [ -n "$evoting_only" ]; then
        warn "The following dataset(s) only exist in the e-voting testdata and will not be selectable:\n$(echo "$evoting_only" | sed 's/^/\t- /')"
    fi
    if [ -n "$dis_only" ]; then
        warn "The following dataset(s) only exist in the Data Integration Service testdata and will not be selectable:\n$(echo "$dis_only" | sed 's/^/\t- /')"
    fi

    if [ -z "$common" ]; then
        error "No dataset is available in both Data Integration Service and e-voting testdata. Aborting."
        exit 1
    fi

    local datasets=()
    while IFS= read -r line; do
        datasets+=("$line")
    done <<< "$common"

    local message="Multiple datasets are available to perform the end-to-end test:"
    local i=1
    for ds in "${datasets[@]}"; do
        message="$message\n\t[$i] $ds"
        i=$((i + 1))
    done
    info "$message"

    local max=$((i - 1))
    read -p "Which dataset do you want to use? [1-$max] (empty answer falls back on choice 1): " response

    if [ -z "$response" ]; then
        response=1
    fi

    if ! [[ "$response" =~ ^[0-9]+$ ]] || [ "$response" -lt 1 ] || [ "$response" -gt "$max" ]; then
        error "Invalid choice '$response'. Expected a number between 1 and $max."
        exit 1
    fi

    DATASET="${datasets[$((response - 1))]}"
    info "Dataset $DATASET selected."
}

# Function to verify that every concrete testdata path consumed downstream exists, so that the script fails fast before starting to prepare the PCs.
# prompt_for_dataset only guarantees the existence of the election-events dataset folder on both sides; the required sub-paths inside that folder and
# the dataset-independent direct-trust / voter-portal-configuration artifacts are checked here.
check_testdata_paths_exist() {
    local required=(
        "$DIS_TESTDATA_HOME/election-events/$DATASET/D0|Data Integration Service election event input (D0)"
        "$EVOTING_TESTDATA_HOME/election-events/$DATASET/D1/data-integration-service|Data Integration Service to Secure Data Manager handover (D1/data-integration-service)"
        "$DIS_TESTDATA_HOME/direct-trust/canton/local_direct_trust_keystore_canton.p12|Canton direct-trust keystore"
        "$DIS_TESTDATA_HOME/direct-trust/canton/local_direct_trust_pw_canton.txt|Canton direct-trust password"
        "$EVOTING_TESTDATA_HOME/voter-portal-configuration|Voter portal configuration"
        "$EVOTING_TESTDATA_HOME/direct-trust/secure-data-manager-setup/local_direct_trust_keystore_sdm_config.p12|Secure Data Manager setup direct-trust keystore"
        "$EVOTING_TESTDATA_HOME/direct-trust/secure-data-manager-setup/local_direct_trust_pw_sdm_config.txt|Secure Data Manager setup direct-trust password"
        "$EVOTING_TESTDATA_HOME/direct-trust/secure-data-manager-tally/local_direct_trust_keystore_sdm_tally.p12|Secure Data Manager tally direct-trust keystore"
        "$EVOTING_TESTDATA_HOME/direct-trust/secure-data-manager-tally/local_direct_trust_pw_sdm_tally.txt|Secure Data Manager tally direct-trust password"
        "$EVOTING_TESTDATA_HOME/direct-trust/verifier/local_direct_trust_keystore_verifier.p12|Verifier direct-trust keystore"
        "$EVOTING_TESTDATA_HOME/direct-trust/verifier/local_direct_trust_pw_verifier.txt|Verifier direct-trust password"
    )

    local missing=0
    local entry required_path label
    for entry in "${required[@]}"; do
        required_path="${entry%%|*}"
        label="${entry##*|}"
        if [ ! -e "$required_path" ]; then
            error "Missing $label at: $required_path"
            missing=1
        fi
    done

    if [ "$missing" -ne 0 ]; then
        error "Required testdata is missing for dataset '$DATASET'. Aborting."
        exit 1
    fi
}

display_packages_found() {
    info "The following packages have been found:"
    declare -A packages
    packages["dis"]="$DATA_INTEGRATION_SERVICE_HOME/target/data-integration-service-*.zip"
    packages["sdm"]="$EVOTING_HOME/secure-data-manager/secure-data-manager-packaging/target/secure-data-manager-package-*.zip"
    packages["verifier"]="$VERIFIER_HOME/verifier-assembly/target/verifier-assembly-*.zip"

    for i in "${!packages[@]}"
    do
      echo -e " - ${BLUE}$i${RESET}: $(basename $(ls ${packages[$i]} 2>/dev/null) 2>/dev/null || echo "none")"
    done
    read -p "Please confirm by pressing any key..." -n 1 -r
}

############
### Main ###
############

if [ -z "$1" ]; then
  if [ -z "$EVOTING_COMPUTERS_HOME" ]; then
    error "EVOTING_COMPUTERS_HOME environment variable is required since --path option has not been provided. See --help for more information."
    exit 1
  fi
  warn "No --path provided. Using the EVOTING_COMPUTERS_HOME environment variable as target directory."
  DIR=$EVOTING_COMPUTERS_HOME
fi
while [[ $# -gt 0 ]]; do
  case $1 in
    --path)
      DIR=$(buildOsPathToScriptPath $2)
      shift
      shift
      ;;
    -h|--help)
      echo "Usage: prepare-computers-e2e.sh [OPTIONS]"
      echo "Setup the different computers needed for an end to end test."
      echo "Pre-requisites:"
      echo -e "- The EVOTING_HOME environment variable must be set."
      echo -e "- The DATA_INTEGRATION_SERVICE_HOME environment variable must be set."
      echo -e "- The VERIFIER_HOME environment variable must be set."
      echo -e "- The EVOTING_INFRASTRUCTURE_HOME environment variable must be set."
      echo -e "- The EVOTING_COMPUTERS_HOME environment variable can optionally be set and is required in case the --path option is not provided."
      echo
      echo "Options:"
      echo -e '--path [DIRECTORY] \t Provide the path to the target directory where the PCs will be created.'
      echo
      exit 0
      ;;
    *)
      info "Unknown option $1"
      exit 1
      ;;
  esac
done

check_mandatory_options

# Prepare target directory (exist or create, is empty)
if [ -d "$DIR" ]; then
    if [ "$(ls -A "$DIR")" ]; then
        prompt_for_deletion
        mkdir -p "$DIR"
    else
        info "Directory exists and is empty."
    fi
else
    mkdir -p "$DIR"
    info "Directory $DIR created."
fi

prompt_for_dataset
check_testdata_paths_exist
display_packages_found

# get the k8s ha-proxy port if any
HA_PROXY_PORT=$(kubectl get svc --namespace=haproxy-controller -o=jsonpath='{.items[0].spec.ports[?(@.port==80)].nodePort}' 2>/dev/null || echo "")

info "Preparing computers to perform an end-to-end. Please wait..."

$EVOTING_INFRASTRUCTURE_HOME/end-to-end/shared/computers/prepare-pc-online.sh \
--path "$DIR" \
--debug-config "$EVOTING_INFRASTRUCTURE_HOME/electron/secure-data-manager-online/debug-config.json" \
--secure-data-manager "$EVOTING_HOME/secure-data-manager/secure-data-manager-packaging/target/secure-data-manager-package-*.zip" \
--seed "_EE_$(grep -A1 '"key": "sdm\.election-event-seed"' "$EVOTING_INFRASTRUCTURE_HOME/electron/secure-data-manager-online/settings.json" | grep -o '"value": "[^"]*' | grep -o '[^"]*$')" \
--settings "$EVOTING_INFRASTRUCTURE_HOME/electron/secure-data-manager-online/settings.json" \
--voter-portal-configuration "$EVOTING_TESTDATA_HOME/voter-portal-configuration" \
--stop-container \
--create-shortcuts \
--skip-delete-unzip-sdm \
--ha-proxy-port "$HA_PROXY_PORT"

$EVOTING_INFRASTRUCTURE_HOME/end-to-end/shared/computers/prepare-pc-setup.sh \
--path "$DIR" \
--debug-config "$EVOTING_INFRASTRUCTURE_HOME/electron/secure-data-manager-setup/debug-config.json" \
--secure-data-manager "$EVOTING_HOME/secure-data-manager/secure-data-manager-packaging/target/secure-data-manager-package-*.zip" \
--data-integration-service "$DATA_INTEGRATION_SERVICE_HOME/target/data-integration-service-*.zip" \
--seed "_EE_$(grep -A1 '"key": "sdm\.election-event-seed"' "$EVOTING_INFRASTRUCTURE_HOME/electron/secure-data-manager-setup/settings.json" | grep -o '"value": "[^"]*' | grep -o '[^"]*$')" \
--settings "$EVOTING_INFRASTRUCTURE_HOME/electron/secure-data-manager-setup/settings.json" \
--secure-data-manager-direct-trust-keystore "$EVOTING_TESTDATA_HOME/direct-trust/secure-data-manager-setup/local_direct_trust_keystore_sdm_config.p12" \
--secure-data-manager-direct-trust-password "$EVOTING_TESTDATA_HOME/direct-trust/secure-data-manager-setup/local_direct_trust_pw_sdm_config.txt" \
--data-integration-service-direct-trust-keystore "$DIS_TESTDATA_HOME/direct-trust/canton/local_direct_trust_keystore_canton.p12" \
--data-integration-service-direct-trust-password "$DIS_TESTDATA_HOME/direct-trust/canton/local_direct_trust_pw_canton.txt" \
--data-integration-service-election-event-input "$DIS_TESTDATA_HOME/election-events/$DATASET/D0" \
--data-integration-service-election-event-output "$EVOTING_TESTDATA_HOME/election-events/$DATASET/D1/data-integration-service" \
--stop-container \
--create-shortcuts \
--skip-unzip-sdm \
--skip-delete-unzip-sdm

$EVOTING_INFRASTRUCTURE_HOME/end-to-end/shared/computers/prepare-pc-tally.sh \
--path "$DIR" \
--debug-config "$EVOTING_INFRASTRUCTURE_HOME/electron/secure-data-manager-tally/debug-config.json" \
--secure-data-manager "$EVOTING_HOME/secure-data-manager/secure-data-manager-packaging/target/secure-data-manager-package-*.zip" \
--seed "_EE_$(grep -A1 '"key": "sdm\.election-event-seed"' "$EVOTING_INFRASTRUCTURE_HOME/electron/secure-data-manager-tally/settings.json" | grep -o '"value": "[^"]*' | grep -o '[^"]*$')" \
--settings "$EVOTING_INFRASTRUCTURE_HOME/electron/secure-data-manager-tally/settings.json" \
--direct-trust-keystore "$EVOTING_TESTDATA_HOME/direct-trust/secure-data-manager-tally/local_direct_trust_keystore_sdm_tally.p12" \
--direct-trust-password "$EVOTING_TESTDATA_HOME/direct-trust/secure-data-manager-tally/local_direct_trust_pw_sdm_tally.txt" \
--stop-container \
--create-shortcuts \
--skip-unzip-sdm

$EVOTING_INFRASTRUCTURE_HOME/end-to-end/shared/computers/prepare-pc-verifier.sh \
--path "$DIR" \
--verifier "$VERIFIER_HOME/verifier-assembly/target/verifier-assembly-*.zip" \
--decryption-password "$(grep -A1 '"key": "sdm\.process\.collect-data-verifier\.zip-password"' "$EVOTING_INFRASTRUCTURE_HOME/electron/secure-data-manager-tally/settings.json" | grep -o '"value": "[^"]*' | grep -o '[^"]*$')" \
--direct-trust-keystore "$EVOTING_TESTDATA_HOME/direct-trust/verifier/local_direct_trust_keystore_verifier.p12" \
--direct-trust-password "$EVOTING_TESTDATA_HOME/direct-trust/verifier/local_direct_trust_pw_verifier.txt" \
--create-shortcuts

info "Computers are now ready to perform an end-to-end test."

open_explorer
