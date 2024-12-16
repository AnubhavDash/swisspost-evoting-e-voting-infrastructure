#!/usr/bin/env bash
#
# (c) Copyright 2024 Swiss Post Ltd.
#
#

# Exit if any line failed
set -e

# Global variables.
PC_NAME="PC-TALLY"

# Secure Data Manager folders.
DIRECT_TRUST_TALLY="direct-trust-tally"
SDM="secure-data-manager"
SDM_WORKSPACE="SDM-workspace"
VERIFIER_OUTPUT="VERIFIER-Output"

DEBUG_CONFIG=''
DIR=''
SECURE_DATA_MANAGER_PACKAGE=''
SEED=''
SETTINGS_JSON=''
DIRECT_TRUST_KEYSTORE=''
DIRECT_TRUST_PASSWORD=''
STOP_CONTAINER=false
CREATE_SHORTCUTS=false
SKIP_UNZIP_SDM=false
SKIP_DELETE_UNZIP_SDM=false

source "${EVOTING_INFRASTRUCTURE_HOME}"/scripts/utils.sh

check_mandatory_options() {
  if [ -z "$DEBUG_CONFIG" ]; then
      error "--debug-config [FILE] option is expected. See --help for more information."
      exit 1
  fi

  if [ -z "$DIR" ]; then
      error "--path [DIRECTORY] option is expected. See --help for more information."
      exit 1
  fi

  if [ -z "$SECURE_DATA_MANAGER_PACKAGE" ]; then
      error "--secure-data-manager [FILE] option is expected. See --help for more information."
      exit 1
  fi

  if [ -z "$SEED" ]; then
      error "--seed [STRING] option is expected. See --help for more information."
      exit 1
  fi

  if [ -z "$SETTINGS_JSON" ]; then
      error "--settings [FILE] option is expected. See --help for more information."
      exit 1
  fi

  if [ -z "$DIRECT_TRUST_KEYSTORE" ]; then
      error "--direct-trust-keystore [FILE] option is expected. See --help for more information."
      exit 1
  fi

  if [ -z "$DIRECT_TRUST_PASSWORD" ]; then
      error "--direct-trust-password [FILE] option is expected. See --help for more information."
      exit 1
  fi
}

create_secure_data_manager_shortcut() {
  if [ "$CREATE_SHORTCUTS" = true ] ; then
    # Check if running on Windows
    if [[ "$(uname -s)" == "MINGW"* ]]; then
      # Check if running with administrative privileges
      if net session > /dev/null 2>&1; then
        info "Creating Secure Data Manager shortcut..."

        # Create the symbolic link
        SYMBOLIC_LINK="$DIR/$PC_NAME - Secure Data Manager"

        # Create the symbolic link using PowerShell
        powershell -Command "New-Item -ItemType SymbolicLink -Path \"$SYMBOLIC_LINK\" -Target \"$PC_TALLY_SDM/SecureDataManager.exe\"" > /dev/null 2>&1;

        info "You can now run $SYMBOLIC_LINK."
        return
      else
        warn "This script does not seem to be running with administrative privileges. Shortcut will NOT be created."
      fi
    else
      warn "This script does not seem to be running on Windows. Shortcut will NOT be created."
    fi
  fi
  info "You can now run $PC_TALLY_SDM/SecureDataManager.exe."
}

prepare_secure_data_manager() {

  # Unzip sdm
  DIR_SDM="$DIR/$SDM"
  if [ "$SKIP_UNZIP_SDM" = false ] ; then
    # Validate the Secure Data Manager package is present
    if compgen -G "$SECURE_DATA_MANAGER_PACKAGE" > /dev/null; then
      info "Secure Data Manager package found with version $(basename $SECURE_DATA_MANAGER_PACKAGE | sed 's/secure-data-manager-package-\(.*\)\.zip/\1/')."
    else
      warn "Impossible to find the packaged Secure Data Manager. Please run the Secure Data Manager packaging to be able to install the Secure Data Manager in ${PC_NAME}. Ignoring."
      exit 0
    fi

    mkdir "$DIR_SDM"
    info "Starting extraction of Secure Data Manager. This may take a while."
    unzip -o "$SECURE_DATA_MANAGER_PACKAGE" -d "$DIR_SDM" > /dev/null
  fi

  info "Configuring Secure Data Manager..."

  PC_TALLY_WORKSPACE="$PC_TALLY_SEED/$SDM_WORKSPACE"
  mkdir -p "$PC_TALLY_WORKSPACE"

  PC_TALLY_VERIFIER_OUTPUT="$PC_TALLY_SEED/$VERIFIER_OUTPUT"
  mkdir -p "$PC_TALLY_VERIFIER_OUTPUT"

  PC_TALLY_DIRECT_TRUST_TALLY="$PC_TALLY/$DIRECT_TRUST_TALLY"
  mkdir -p "$PC_TALLY_DIRECT_TRUST_TALLY"

  cp "$DIRECT_TRUST_KEYSTORE" "$PC_TALLY_DIRECT_TRUST_TALLY"
  cp "$DIRECT_TRUST_PASSWORD" "$PC_TALLY_DIRECT_TRUST_TALLY"

  PC_TALLY_SDM="$PC_TALLY/$SDM"
  cp -R "$DIR_SDM" "$PC_TALLY"

  if [[ "$(uname -s)" == "Darwin" ]]; then
    cp "$DEBUG_CONFIG" "$PC_TALLY_SDM/SecureDataManager.app/Contents/Resources/app/electron"
    cp "$SETTINGS_JSON" "$PC_TALLY_SDM/SecureDataManager.app/Contents/Resources/app/electron"
    PC_TALLY_SETTINGS_FILE="$PC_TALLY_SDM/SecureDataManager.app/Contents/Resources/app/electron/settings.json"
  else
    cp "$DEBUG_CONFIG" "$PC_TALLY_SDM/resources/app/electron"
    cp "$SETTINGS_JSON" "$PC_TALLY_SDM/resources/app/electron"
    PC_TALLY_SETTINGS_FILE="$PC_TALLY_SDM/resources/app/electron/settings.json"
  fi

  sed -i "s#\"value\": \"OUTPUT_VERIFIER_PATH_TO_REPLACE\"#\"value\": \"$(path2win $PC_TALLY_VERIFIER_OUTPUT)\"#" "$PC_TALLY_SETTINGS_FILE"
  sed -i "s#\"value\": \"TALLY_WORKSPACE_TO_REPLACE\"#\"value\": \"$(path2win $PC_TALLY_WORKSPACE)\"#" "$PC_TALLY_SETTINGS_FILE"
  sed -i "s#\"value\": \"DIRECT_TRUST_TALLY_PATH_TO_REPLACE\"#\"value\": \"$(path2win $PC_TALLY_DIRECT_TRUST_TALLY/local_direct_trust_keystore_sdm_tally.p12)\"#" "$PC_TALLY_SETTINGS_FILE"
  sed -i "s#\"value\": \"DIRECT_TRUST_PWD_TALLY_PATH_TO_REPLACE\"#\"value\": \"$(path2win $PC_TALLY_DIRECT_TRUST_TALLY/local_direct_trust_pw_sdm_tally.txt)\"#" "$PC_TALLY_SETTINGS_FILE"

  if [ "$SKIP_DELETE_UNZIP_SDM" = false ] ; then
    info "Removing originally extracted Secure Data Manager package..."
    rm -rf "$DIR_SDM"
  fi

  if [ "$STOP_CONTAINER" = true ] ; then
    # Stop Secure Data Manager dockerized instance if exist.
    info "Stopping Docker Secure Data Manager tally..."
    kubectl -n local scale --replicas=0 deployment/secure-data-manager-tally > /dev/null 2>&1 || true
  fi

  create_secure_data_manager_shortcut
}

############
### Main ###
############

absolutePath

while [[ $# -gt 0 ]]; do
  case $1 in
    --debug-config)
      DEBUG_CONFIG=$(path2msys "$2")
      shift
      shift
      ;;
    --path)
      DIR=$(path2msys "$2")
      shift
      shift
      ;;
    --secure-data-manager)
      SECURE_DATA_MANAGER_PACKAGE=$(path2msys "$2")
      shift
      shift
      ;;
    --seed)
      SEED="$2"
      shift
      shift
      ;;
    --settings)
      SETTINGS_JSON=$(path2msys "$2")
      shift
      shift
      ;;
    --direct-trust-keystore)
      DIRECT_TRUST_KEYSTORE=$(path2msys "$2")
      shift
      shift
      ;;
    --direct-trust-password)
      DIRECT_TRUST_PASSWORD=$(path2msys "$2")
      shift
      shift
      ;;
    --stop-container)
      STOP_CONTAINER=true
      shift
      ;;
    --create-shortcuts)
      CREATE_SHORTCUTS=true
      shift
      ;;
    --skip-unzip-sdm)
      SKIP_UNZIP_SDM=true
      shift
      ;;
    --skip-delete-unzip-sdm)
      SKIP_DELETE_UNZIP_SDM=true
      shift
      ;;
    -h|--help)
      echo "Usage: prepare-pc-tally.sh [OPTIONS]"
      echo "Prepare the tally PC. The script will initiate the needed folders for executing:"
      echo -e '\t - the Secure Data Manager'
      echo
      echo "Options:"
      echo -e '--debug-config [FILE] \t\t Provide the path to the debug configuration file to be used in the Secure Data Manager.'
      echo -e '--path [DIRECTORY] \t\t Provide the path to the target directory where the PC will be created.'
      echo -e '--secure-data-manager [FILE] \t Provide the path to the Secure Data Manager package file to be installed.'
      echo -e '--seed [STRING] \t\t Provide the seed string.'
      echo -e '--settings [FILE] \t\t Provide the path to the settings file to be used in the Secure Data Manager.'
      echo -e '--direct-trust-keystore [FILE] \t Provide the path to the direct trust keystore file to be used in the Secure Data Manager.'
      echo -e '--direct-trust-password [FILE] \t Provide the path to the direct trust password file to be used in the Secure Data Manager.'
      echo -e '--stop-container \t\t\t Optional: stop the Secure Data Manager tally container.'
      echo -e '--create-shortcuts \t\t Optional: create shortcuts for the applications in provided path directory.'
      echo -e '--skip-unzip-sdm \t\t Optional: skip the unzip of the Secure Data Manager package.'
      echo -e '--skip-delete-unzip-sdm \t Optional: skip the deletion of the unzipped Secure Data Manager package.'
      echo
      exit 0
      ;;
    *)
      error "Unknown option $1"
      exit 1
      ;;
  esac
done

check_mandatory_options

PC_TALLY="$DIR/$PC_NAME"

# Prepare target directory (exist or create, is empty)
if [ -d "$DIR" ]
then
	if [ -d "$PC_TALLY" ]; then
     error "$PC_TALLY already exists. Consider removing it before retrying. Exiting."
     exit 1
	fi
else
  mkdir -p "$DIR"
	info "Directory $DIR created."
fi

info "Creating $PC_TALLY..."
mkdir "$PC_TALLY"

PC_TALLY_SEED="$PC_TALLY/$SEED"
mkdir "$PC_TALLY_SEED"

prepare_secure_data_manager
