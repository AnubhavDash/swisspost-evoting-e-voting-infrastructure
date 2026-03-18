#!/usr/bin/env bash
#
# (c) Copyright 2025 Swiss Post Ltd.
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
EVOTING_TESTDATA_HOME=$(buildOsPathToScriptPath "$EVOTING_TESTDATA_HOME")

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

  if [ -z "$EVOTING_TESTDATA_HOME" ]; then
      error "EVOTING_TESTDATA_HOME environment variable is required. See --help for more information."
      exit 1
  fi
}

# Function to prompt the user for which dataset to use
prompt_for_dataset() {
    info "Multiple datasets are available to perform the end-to-end test:\n\t[1] Post_E2E_DEV\n\t[2] Post_E2E_DEV_1000\n\t[3] Post_E2E_DEV_10000\n\t[4] Post_E2E_DEV_primary_secondary\n\t[5] Post_E2E_DEV_lists_and_write_ins"
    read -p "Which dataset do you want to use? [1/2/3/4/5] (empty answer falls back on choice 1): " response
    case "$response" in
        2)
            DATASET='Post_E2E_DEV_1000'
            ;;
        3)
            DATASET='Post_E2E_DEV_10000'
            ;;
        4)
            DATASET='Post_E2E_DEV_primary_secondary'
            ;;
        5)
            DATASET='Post_E2E_DEV_lists_and_write_ins'
            ;;
        *)
            ;;
    esac

    info "Dataset $DATASET selected."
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
      echo -e "- The EVOTING_TESTDATA_HOME environment variable must be set."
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
--data-integration-service-direct-trust-keystore "$EVOTING_TESTDATA_HOME/direct-trust/canton/local_direct_trust_keystore_canton.p12" \
--data-integration-service-direct-trust-password "$EVOTING_TESTDATA_HOME/direct-trust/canton/local_direct_trust_pw_canton.txt" \
--data-integration-service-election-event-input "$EVOTING_TESTDATA_HOME/election-events/$DATASET/D0" \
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
