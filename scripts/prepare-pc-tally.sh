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
SDM_OUTPUT="SDM-Output"
VERIFIER_OUTPUT="VERIFIER-Output"

DEBUG_CONFIG=''
DIR=''
SECURE_DATA_MANAGER_PACKAGE=''
SEED=''
SETTINGS_JSON=''
DIRECT_TRUST_KEYSTORE=''
DIRECT_TRUST_PASSWORD=''
STOP_DOCKER=false
CREATE_SHORTCUTS=false
SKIP_UNZIP_SDM=false
SKIP_DELETE_UNZIP_SDM=false

# Function to echo with current timestamp.
log() {
    echo "[$(date +"%T")] $1"
}

check_mandatory_options() {
  if [ -z "$DEBUG_CONFIG" ]; then
      log "--debug-config [FILE] option is expected. See --help for more information."
      exit 1
  fi

  if [ -z "$DIR" ]; then
      log "--path [DIRECTORY] option is expected. See --help for more information."
      exit 1
  fi

  if [ -z "$SECURE_DATA_MANAGER_PACKAGE" ]; then
      log "--secure-data-manager [FILE] option is expected. See --help for more information."
      exit 1
  fi

  if [ -z "$SEED" ]; then
      log "--seed [STRING] option is expected. See --help for more information."
      exit 1
  fi

  if [ -z "$SETTINGS_JSON" ]; then
      log "--settings [FILE] option is expected. See --help for more information."
      exit 1
  fi

  if [ -z "$DIRECT_TRUST_KEYSTORE" ]; then
      log "--direct-trust-keystore [FILE] option is expected. See --help for more information."
      exit 1
  fi

  if [ -z "$DIRECT_TRUST_PASSWORD" ]; then
      log "--direct-trust-password [FILE] option is expected. See --help for more information."
      exit 1
  fi
}

prepare_secure_data_manager() {

  # Unzip sdm
  DIR_SDM="$DIR/$SDM"
  if [ "$SKIP_UNZIP_SDM" = false ] ; then
    # Validate the Secure Data Manager package is present
    if compgen -G "$SECURE_DATA_MANAGER_PACKAGE" > /dev/null; then
      log "Secure Data Manager package found with version $(basename $SECURE_DATA_MANAGER_PACKAGE | sed 's/secure-data-manager-package-\(.*\)\.zip/\1/')."
    else
      log "WARN: Impossible to find the packaged Secure Data Manager. Please run the Secure Data Manager packaging to be able to install the Secure Data Manager in ${PC_NAME}. Ignoring."
      exit 0
    fi

    mkdir "$DIR_SDM"
    log "Starting extraction of Secure Data Manager. This may take a while."
    unzip -o "$SECURE_DATA_MANAGER_PACKAGE" -d "$DIR_SDM" > /dev/null
  fi

  log "Configuring Secure Data Manager..."

  PC_TALLY_WORKSPACE="$PC_TALLY_SEED/$SDM_WORKSPACE"
  mkdir -p "$PC_TALLY_WORKSPACE"

  PC_TALLY_OUTPUT="$PC_TALLY_SEED/$SDM_OUTPUT"
  mkdir -p "$PC_TALLY_OUTPUT"

  PC_TALLY_VERIFIER_OUTPUT="$PC_TALLY_SEED/$VERIFIER_OUTPUT"
  mkdir -p "$PC_TALLY_VERIFIER_OUTPUT"

  PC_TALLY_DIRECT_TRUST_TALLY="$PC_TALLY/$DIRECT_TRUST_TALLY"
  mkdir -p "$PC_TALLY_DIRECT_TRUST_TALLY"

  cp "$DIRECT_TRUST_KEYSTORE" "$PC_TALLY_DIRECT_TRUST_TALLY"
  cp "$DIRECT_TRUST_PASSWORD" "$PC_TALLY_DIRECT_TRUST_TALLY"

  PC_TALLY_SDM="$PC_TALLY/$SDM"
  cp -R "$DIR_SDM" "$PC_TALLY"

  cp "$DEBUG_CONFIG" "$PC_TALLY_SDM/resources/app/electron"
  cp "$SETTINGS_JSON" "$PC_TALLY_SDM/resources/app/electron"

  PC_TALLY_SETTINGS_FILE="$PC_TALLY_SDM/resources/app/electron/settings.json"
  sed -i "s#\"value\": \"OUTPUT_PATH_TO_REPLACE\"#\"value\": \"$PC_TALLY_OUTPUT\"#" "$PC_TALLY_SETTINGS_FILE"
  sed -i "s#\"value\": \"OUTPUT_PRINT_PATH_TO_REPLACE\"#\"value\": \"$PC_TALLY_PRINT_OUTPUT\"#" "$PC_TALLY_SETTINGS_FILE"
  sed -i "s#\"value\": \"OUTPUT_VERIFIER_PATH_TO_REPLACE\"#\"value\": \"$PC_TALLY_VERIFIER_OUTPUT\"#" "$PC_TALLY_SETTINGS_FILE"
  sed -i "s#\"value\": \"TALLY_WORKSPACE_TO_REPLACE\"#\"value\": \"$PC_TALLY_WORKSPACE\"#" "$PC_TALLY_SETTINGS_FILE"
  PC_TALLY_DIRECT_TRUST_TALLY_PATH="$PC_TALLY_DIRECT_TRUST_TALLY/signing_keystore_sdm_tally.p12"
  PC_TALLY_DIRECT_TRUST_TALLY_PWD_TALLY_PATH="$PC_TALLY_DIRECT_TRUST_TALLY/signing_pw_sdm_tally.txt"
  sed -i "s#\"value\": \"DIRECT_TRUST_TALLY_PATH_TO_REPLACE\"#\"value\": \"$PC_TALLY_DIRECT_TRUST_TALLY_PATH\"#" "$PC_TALLY_SETTINGS_FILE"
  sed -i "s#\"value\": \"DIRECT_TRUST_PWD_TALLY_PATH_TO_REPLACE\"#\"value\": \"$PC_TALLY_DIRECT_TRUST_TALLY_PWD_TALLY_PATH\"#" "$PC_TALLY_SETTINGS_FILE"

  if [ "$SKIP_DELETE_UNZIP_SDM" = false ] ; then
    log "Removing originally extracted Secure Data Manager package..."
    rm -rf "$DIR_SDM"
  fi

  if [ "$STOP_DOCKER" = true ] ; then
    # Stop Secure Data Manager dockerized instance if exist.
    log "Stopping Docker Secure Data Manager tally container..."
    docker stop secure-data-manager-tally > /dev/null 2>&1 || true
  fi

  if [ "$CREATE_SHORTCUTS" = true ] ; then
    log "Creating Secure Data Manager shortcut..."
    SYMBOLIC_LINK="$DIR/$PC_NAME - Secure Data Manager"

    # Create the symbolic link using PowerShell
    powershell -Command "New-Item -ItemType SymbolicLink -Path \"$SYMBOLIC_LINK\" -Target \"$PC_TALLY_SDM/SecureDataManager.exe\""

    log "You can now run $SYMBOLIC_LINK."
  else
    log "You can now run $PC_TALLY_SDM/SecureDataManager.exe."
  fi
}

############
### Main ###
############

while [[ $# -gt 0 ]]; do
  case $1 in
    --debug-config)
      DEBUG_CONFIG="$2"
      shift
      shift
      ;;
    --path)
      DIR=$(cygpath.exe --mixed -a "$2")
      shift
      shift
      ;;
    --secure-data-manager)
      SECURE_DATA_MANAGER_PACKAGE="$2"
      shift
      shift
      ;;
    --seed)
      SEED="$2"
      shift
      shift
      ;;
    --settings)
      SETTINGS_JSON="$2"
      shift
      shift
      ;;
    --direct-trust-keystore)
      DIRECT_TRUST_KEYSTORE="$2"
      shift
      shift
      ;;
    --direct-trust-password)
      DIRECT_TRUST_PASSWORD="$2"
      shift
      shift
      ;;
    --stop-docker)
      STOP_DOCKER=true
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
      echo -e '--stop-docker \t\t\t Optional: stop the Docker Secure Data Manager tally container.'
      echo -e '--create-shortcuts \t\t Optional: create shortcuts for the applications in provided path directory.'
      echo -e '--skip-unzip-sdm \t\t Optional: skip the unzip of the Secure Data Manager package.'
      echo -e '--skip-delete-unzip-sdm \t Optional: skip the deletion of the unzipped Secure Data Manager package.'
      echo
      exit 0
      ;;
    *)
      log "Unknown option $1"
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
     log "$PC_TALLY already exists. Consider removing it before retrying. Exiting."
     exit 1
	fi
else
  mkdir -p "$DIR"
	log "Directory $DIR created."
fi

log "Creating $PC_TALLY..."
mkdir "$PC_TALLY"

PC_TALLY_SEED="$PC_TALLY/$SEED"
mkdir "$PC_TALLY_SEED"

prepare_secure_data_manager
