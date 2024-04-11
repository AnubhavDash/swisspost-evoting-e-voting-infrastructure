#!/usr/bin/env bash
#
# (c) Copyright 2024 Swiss Post Ltd.
#
#
# Script to create the tally PC to test the end-to-end process in a situation closer to production.
# The script will initiate the needed folders for executing:
# - the setup Secure Data Manager.
#
# Usage:
# - ./prepare-pc-tally.sh <path_to_target_directory>
#
# Pre-requisites:
# - The EVOTING_HOME environment variable must be set.
# - The EVOTING_INFRASTRUCTURE_HOME environment variable must be set.
#

# Exit if any line failed
set -e

DIR=$(cygpath.exe --mixed -a "$1")
EV_HOME=$(cygpath.exe --mixed -a "$EVOTING_HOME")

# Global variables.
PC_NAME="PC-TALLY"
PC_TALLY="$DIR/$PC_NAME"
SEED="_EE_"$(jq -r '.[0].properties[] | select(.key == "sdm.election.event.seed") | .value' "$EVOTING_INFRASTRUCTURE_HOME/testdata/secure-data-manager-tally/electron/settings.json")

# Secure Data Manager folders.
DIRECT_TRUST_TALLY="direct-trust-tally"
SDM="secure-data-manager"
SDM_WORKSPACE="SDM-workspace"
SDM_OUTPUT="SDM-Output"
VERIFIER_OUTPUT="VERIFIER-Output"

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

  PC_TALLY_WORKSPACE="$PC_TALLY_SEED/$SDM_WORKSPACE"
  mkdir -p "$PC_TALLY_WORKSPACE"

  PC_TALLY_OUTPUT="$PC_TALLY_SEED/$SDM_OUTPUT"
  mkdir -p "$PC_TALLY_OUTPUT"

  PC_TALLY_VERIFIER_OUTPUT="$PC_TALLY_SEED/$VERIFIER_OUTPUT"
  mkdir -p "$PC_TALLY_VERIFIER_OUTPUT"

  PC_TALLY_DIRECT_TRUST_TALLY="$PC_TALLY/$DIRECT_TRUST_TALLY"
  mkdir -p "$PC_TALLY_DIRECT_TRUST_TALLY"
  cp -R "$EVOTING_INFRASTRUCTURE_HOME/testdata/secure-data-manager-tally/direct-trust/." "$PC_TALLY_DIRECT_TRUST_TALLY"

  PC_TALLY_SDM="$PC_TALLY/$SDM"
  cp -R "$DIR_SDM" "$PC_TALLY"

  cp -R "$EVOTING_INFRASTRUCTURE_HOME/testdata/secure-data-manager-tally/electron/." "$PC_TALLY_SDM/resources/app/electron"

  PC_TALLY_SETTINGS_FILE="$PC_TALLY_SDM/resources/app/electron/settings.json"
  sed -i "s#\"value\": \"OUTPUT_PATH_TO_REPLACE\"#\"value\": \"$PC_TALLY_OUTPUT\"#" "$PC_TALLY_SETTINGS_FILE"
  sed -i "s#\"value\": \"OUTPUT_PRINT_PATH_TO_REPLACE\"#\"value\": \"$PC_TALLY_PRINT_OUTPUT\"#" "$PC_TALLY_SETTINGS_FILE"
  sed -i "s#\"value\": \"OUTPUT_VERIFIER_PATH_TO_REPLACE\"#\"value\": \"$PC_TALLY_VERIFIER_OUTPUT\"#" "$PC_TALLY_SETTINGS_FILE"
  sed -i "s#\"value\": \"TALLY_WORKSPACE_TO_REPLACE\"#\"value\": \"$PC_TALLY_WORKSPACE\"#" "$PC_TALLY_SETTINGS_FILE"
  PC_TALLY_DIRECT_TRUST_TALLY_PATH="$PC_TALLY_DIRECT_TRUST_TALLY/signing_keystore_sdm_tally.p12"
  PC_TALLY_DIRECT_TRUST_TALLY_PWD_TALLY_PATH="$PC_TALLY_DIRECT_TRUST_TALLY/signing_pw_sdm_tally.txt"
  sed -i "s#\"value\": \"DIRECT_TRUST_TALLY_PATH_TO_REPLACE\"#\"value\": \"$PC_TALLY_DIRECT_TRUST_TALLY_PATH\"#" "$PC_TALLY_SETTINGS_FILE"
  sed -i "s#\"value\": \"DIRECT_TRUST_PWD_TALLY_PATH_TO_REPLACE\"#\"value\": \"$PC_TALLY_DIRECT_TRUST_TALLY_PWD_TALLY_PATH\"#" "$PC_TALLY_SETTINGS_FILE"

  log "Removing originally extracted Secure Data Manager package..."
  rm -rf "$DIR_SDM"

  # Stop Secure Data Manager dockerized instance if exist.
  log "Stopping Docker Secure Data Manager tally container..."
  docker stop secure-data-manager-tally > /dev/null 2>&1

  log "You can now run $PC_TALLY_SDM/SecureDataManager.exe application."
}

############
### Main ###
############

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
