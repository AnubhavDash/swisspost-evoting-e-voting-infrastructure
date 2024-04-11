#!/usr/bin/env bash
#
# (c) Copyright 2024 Swiss Post Ltd.
#
#
# Script to create the setup PC to test the end-to-end process in a situation closer to production.
# The script will initiate the needed folders for executing:
# - the setup Secure Data Manager.
# - the Data Integration Service.
#
# Usage:
# - ./prepare-pc-setup.sh <path_to_target_directory>
#
# Pre-requisites:
# - The EVOTING_HOME environment variable must be set.
# - The DATA_INTEGRATION_SERVICE_HOME environment variable must be set.
# - The EVOTING_INFRASTRUCTURE_HOME environment variable must be set.
#

# Exit if any line failed
set -e

DIR=$(cygpath.exe --mixed -a "$1")
EV_HOME=$(cygpath.exe --mixed -a "$EVOTING_HOME")
DIS_HOME=$(cygpath.exe --mixed -a "$DATA_INTEGRATION_SERVICE_HOME")

# Global variables.
PC_NAME="PC-SETUP"
PC_SETUP="$DIR/$PC_NAME"
SEED="_EE_"$(jq -r '.[0].properties[] | select(.key == "sdm.election.event.seed") | .value' "$EVOTING_INFRASTRUCTURE_HOME/testdata/secure-data-manager-setup/electron/settings.json")

# Secure Data Manager folders.
DIRECT_TRUST_SETUP="direct-trust-setup"
PRINT_OUTPUT="Print-Output"
SDM="secure-data-manager"
SDM_WORKSPACE="SDM-workspace"
SDM_OUTPUT="SDM-Output"
VERIFIER_OUTPUT="VERIFIER-Output"

# Data Integration Service folders.
DIRECT_TRUST_CANTON="direct-trust-canton"
DATA_INTEGRATION_SERVICE="data-integration-service"
DIS_INPUT="DIS-input"
DIS_OUTPUT="DIS-output"

# Function to echo with current timestamp.
log() {
    echo "[$(date +"%T")] $1"
}

prepare_secure_data_manager() {
  # Validate the Secure Data Manager package is present
  if compgen -G "$EV_HOME/secure-data-manager/secure-data-manager-packaging/target/secure-data-manager-package-*.zip" > /dev/null; then
    log "Secure Data Manager package found."
  else
    log "WARN: Impossible to find the packaged Secure Data Manager. Please run the Secure Data Manager packaging to be able to install the Secure Data Manager in ${PC_NAME}. Ignoring."
    exit 0
  fi

  # Unzip sdm
  DIR_SDM="$DIR/$SDM"
  mkdir "$DIR_SDM"
  log "Starting extraction of Secure Data Manager. This may take a while."
  unzip -o "$EV_HOME/secure-data-manager/secure-data-manager-packaging/target/secure-data-manager-package-*" -d "$DIR_SDM" > /dev/null
  log "Extraction finished."

  PC_SETUP_SDM_WORKSPACE="$PC_SETUP_SEED/$SDM_WORKSPACE"
  mkdir -p "$PC_SETUP_SDM_WORKSPACE"

  PC_SETUP_SDM_OUTPUT="$PC_SETUP_SEED/$SDM_OUTPUT"
  mkdir -p "$PC_SETUP_SDM_OUTPUT"

  PC_SETUP_PRINT_OUTPUT="$PC_SETUP_SEED/$PRINT_OUTPUT"
  mkdir -p "$PC_SETUP_PRINT_OUTPUT"

  PC_SETUP_VERIFIER_OUTPUT="$PC_SETUP_SEED/$VERIFIER_OUTPUT"
  mkdir -p "$PC_SETUP_VERIFIER_OUTPUT"

  PC_SETUP_DIRECT_TRUST_SETUP="$PC_SETUP/$DIRECT_TRUST_SETUP"
  mkdir -p "$PC_SETUP_DIRECT_TRUST_SETUP"
  cp -R "$EVOTING_INFRASTRUCTURE_HOME/testdata/secure-data-manager-setup/direct-trust/." "$PC_SETUP_DIRECT_TRUST_SETUP"

  PC_SETUP_SDM="$PC_SETUP/$SDM"
  cp -R "$DIR_SDM" "$PC_SETUP"

  cp -R "$EVOTING_INFRASTRUCTURE_HOME/testdata/secure-data-manager-setup/electron/." "$PC_SETUP_SDM/resources/app/electron"

  PC_SETUP_SETTINGS_FILE="$PC_SETUP_SDM/resources/app/electron/settings.json"
  sed -i "s#\"value\": \"OUTPUT_PATH_TO_REPLACE\"#\"value\": \"$PC_SETUP_SDM_OUTPUT\"#" "$PC_SETUP_SETTINGS_FILE"
  sed -i "s#\"value\": \"OUTPUT_PRINT_PATH_TO_REPLACE\"#\"value\": \"$PC_SETUP_PRINT_OUTPUT\"#" "$PC_SETUP_SETTINGS_FILE"
  sed -i "s#\"value\": \"OUTPUT_VERIFIER_PATH_TO_REPLACE\"#\"value\": \"$PC_SETUP_VERIFIER_OUTPUT\"#" "$PC_SETUP_SETTINGS_FILE"
  sed -i "s#\"value\": \"SETUP_WORKSPACE_TO_REPLACE\"#\"value\": \"$PC_SETUP_SDM_WORKSPACE\"#" "$PC_SETUP_SETTINGS_FILE"
  PC_SETUP_DIRECT_TRUST_SETUP_PATH="$PC_SETUP_DIRECT_TRUST_SETUP/signing_keystore_sdm_config.p12"
  PC_SETUP_DIRECT_TRUST_PWD_SETUP_PATH="$PC_SETUP_DIRECT_TRUST_SETUP/signing_pw_sdm_config.txt"
  sed -i "s#\"value\": \"DIRECT_TRUST_SETUP_PATH_TO_REPLACE\"#\"value\": \"$PC_SETUP_DIRECT_TRUST_SETUP_PATH\"#" "$PC_SETUP_SETTINGS_FILE"
  sed -i "s#\"value\": \"DIRECT_TRUST_PWD_SETUP_PATH_TO_REPLACE\"#\"value\": \"$PC_SETUP_DIRECT_TRUST_PWD_SETUP_PATH\"#" "$PC_SETUP_SETTINGS_FILE"

  log "Removing originally extracted Secure Data Manager package..."
  rm -rf "$DIR_SDM"

  # Stop Secure Data Manager dockerized instance if exist.
  log "Stopping Docker Secure Data Manager setup container..."
  docker stop secure-data-manager-setup > /dev/null 2>&1

  log "You can now run $PC_SETUP_SDM/SecureDataManager.exe application."
}

prepare_data_integration_service() {
  # Validate the Data Integration Service assembly is present
  if compgen -G "$DIS_HOME/target/data-integration-service-*.zip" > /dev/null; then
    log "Data Integration Service assembly found."
  else
    log "WARN: Impossible to find the assembled Data Integration Service. Please run the Data Integration Service assembly to be able to install the Data Integration Service in ${PC_NAME}. Ignoring."
    exit 0
  fi

  # Unzip Data Integration Service
  DIR_DIS="$DIR/$DATA_INTEGRATION_SERVICE"
  mkdir "$DIR_DIS"

  log "Starting extraction of Data Integration Service. This may take a while."
  unzip -o "$DIS_HOME/target/data-integration-service-*.zip" -d "$DIR_DIS" > /dev/null
  log "Extraction finished."

  PC_SETUP_DIS_INPUT="$PC_SETUP/$SEED/$DIS_INPUT"
  mkdir -p "$PC_SETUP_DIS_INPUT"

  PC_SETUP_DIS_OUTPUT="$PC_SETUP/$SEED/$DIS_OUTPUT"
  mkdir -p "$PC_SETUP_DIS_OUTPUT"

  PC_SETUP_DIRECT_TRUST_CANTON="$PC_SETUP/$DIRECT_TRUST_CANTON"
  mkdir -p "$PC_SETUP_DIRECT_TRUST_CANTON"
  cp -R "$EVOTING_INFRASTRUCTURE_HOME/testdata/canton/direct-trust/." "$PC_SETUP_DIRECT_TRUST_CANTON"

  PC_SETUP_DATA_INTEGRATION_SERVICE="$PC_SETUP/$DATA_INTEGRATION_SERVICE"
  cp -R "$DIR_DIS" "$PC_SETUP"

  cp -R "$EVOTING_INFRASTRUCTURE_HOME/testdata/tools/DIS/Post_E2E_DEV/input/." "$PC_SETUP_DIS_INPUT"

  PC_SETUP_DIRECT_TRUST_CANTON_PATH="$PC_SETUP_DIRECT_TRUST_CANTON/signing_keystore_canton.p12"
  PC_SETUP_DIRECT_TRUST_CANTON_PWD_PATH="$PC_SETUP_DIRECT_TRUST_CANTON/signing_pw_canton.txt"

  {
    echo "direct.trust.keystore.location.canton=$PC_SETUP_DIRECT_TRUST_CANTON_PATH"
    echo "direct.trust.keystore.password.location.canton=$PC_SETUP_DIRECT_TRUST_CANTON_PWD_PATH"
    echo "directory.source=$PC_SETUP_DIS_INPUT"
    echo "directory.target=$PC_SETUP_DIS_OUTPUT"
    echo "bypass.checkConsistency.dates=true"
  } >> "$PC_SETUP_DATA_INTEGRATION_SERVICE"/application.properties

  {
    echo "java -jar $(ls $PC_SETUP_DATA_INTEGRATION_SERVICE/data-integration-service-*.jar)"
  } >> "$PC_SETUP_DATA_INTEGRATION_SERVICE"/run-data-integration-service.bat

  log "Removing originally extracted Data Integration Service assembly..."
  rm -rf "$DIR_DIS"

  log "You can now run $PC_SETUP_DATA_INTEGRATION_SERVICE/${DATA_INTEGRATION_SERVICE}.jar application."
}

############
### Main ###
############

# Prepare target directory (exist or create, is empty)
if [ -d "$DIR" ]
then
	if [ -d "$PC_SETUP" ]; then
     log "$PC_SETUP already exists. Consider removing it before retrying. Exiting."
     exit 1
	fi
else
  mkdir -p "$DIR"
	log "Directory $DIR created."
fi

log "Creating $PC_SETUP..."
mkdir "$PC_SETUP"

PC_SETUP_SEED="$PC_SETUP/$SEED"
mkdir "$PC_SETUP_SEED"

prepare_secure_data_manager
prepare_data_integration_service
