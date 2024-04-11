#!/usr/bin/env bash
#
# (c) Copyright 2024 Swiss Post Ltd.
#
#
# Script to create the online PC to test the end-to-end process in a situation closer to production.
# The script will initiate the needed folders for executing:
# - the setup Secure Data Manager.
#
# Usage:
# - ./prepare-pc-online.sh <path_to_target_directory>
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
PC_NAME="PC-ONLINE"
PC_ONLINE="$DIR/$PC_NAME"
SEED="_EE_"$(jq -r '.[0].properties[] | select(.key == "sdm.election.event.seed") | .value' "$EVOTING_INFRASTRUCTURE_HOME/testdata/secure-data-manager-online/electron/settings.json")

# Secure Data Manager folders.
SDM="secure-data-manager"
SDM_WORKSPACE="SDM-workspace"
SDM_OUTPUT="SDM-Output"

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

  PC_ONLINE_WORKSPACE="$PC_ONLINE_SEED/$SDM_WORKSPACE"
  mkdir -p "$PC_ONLINE_WORKSPACE"

  PC_ONLINE_OUTPUT="$PC_ONLINE_SEED/$SDM_OUTPUT"
  mkdir -p "$PC_ONLINE_OUTPUT"

  PC_ONLINE_SDM="$PC_ONLINE/$SDM"
  cp -R "$DIR_SDM" "$PC_ONLINE"

  cp -R "$EVOTING_INFRASTRUCTURE_HOME/testdata/secure-data-manager-online/electron/." "$PC_ONLINE_SDM/resources/app/electron"

  PC_ONLINE_SETTINGS_FILE="$PC_ONLINE_SDM/resources/app/electron/settings.json"
  sed -i "s#\"value\": \"OUTPUT_PATH_TO_REPLACE\"#\"value\": \"$PC_ONLINE_OUTPUT\"#" "$PC_ONLINE_SETTINGS_FILE"
  sed -i "s#\"value\": \"ONLINE_WORKSPACE_TO_REPLACE\"#\"value\": \"$PC_ONLINE_WORKSPACE\"#" "$PC_ONLINE_SETTINGS_FILE"

  log "Removing originally extracted Secure Data Manager package..."
  rm -rf "$DIR_SDM"

  # Stop Secure Data Manager dockerized instance if exist.
  log "Stopping Docker Secure Data Manager online container..."
  docker stop secure-data-manager-online > /dev/null 2>&1

  log "You can now run $PC_ONLINE_SDM/SecureDataManager.exe application."
}

############
### Main ###
############

# Prepare target directory (exist or create, is empty)
if [ -d "$DIR" ]
then
	if [ -d "$PC_ONLINE" ]; then
     log "$PC_ONLINE already exists. Consider removing it before retrying. Exiting."
     exit 1
	fi
else
  mkdir -p "$DIR"
	log "Directory $DIR created."
fi

log "Creating $PC_ONLINE..."
mkdir "$PC_ONLINE"

PC_ONLINE_SEED="$PC_ONLINE/$SEED"
mkdir "$PC_ONLINE_SEED"

prepare_secure_data_manager
