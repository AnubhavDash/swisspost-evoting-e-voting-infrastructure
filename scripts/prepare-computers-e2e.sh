#!/usr/bin/env bash
#
# (c) Copyright 2024 Swiss Post Ltd.
#

# Script to setup the different computers needed for an end to end test.
#
# Usage:
# - ./prepare-computers-e2e.sh <path_to_target_directory>
#
# Pre-requisites:
# - The EVOTING_HOME environment variable must be set.
# - The DATA_INTEGRATION_SERVICE_HOME environment variable must be set.
# - The VERIFIER_HOME environment variable must be set.
# - The EVOTING_INFRASTRUCTURE_HOME environment variable must be set.
#

set -o errexit

DIR=$(cygpath.exe --mixed -a "$1")

# Function to echo with current timestamp.
log() {
    echo "[$(date +"%T")] $1"
}

# Prepare target directory (exist or create, is empty)
if [ -d "$DIR" ]
then
	if [ "$(ls -A "$DIR")" ]; then
     log "$DIR already exists and is not empty. Consider removing it or emptying it before retrying. Exiting."
     exit 1
	else
    log "$DIR exists and is empty."
	fi
else
  mkdir -p "$DIR"
	log "Directory $DIR created."
fi

log "Preparing computers to perform an end-to-end. Please wait..."

${EVOTING_INFRASTRUCTURE_HOME}/scripts/prepare-pc-online.sh "${DIR}"
${EVOTING_INFRASTRUCTURE_HOME}/scripts/prepare-pc-setup.sh "${DIR}"
${EVOTING_INFRASTRUCTURE_HOME}/scripts/prepare-pc-tally.sh "${DIR}"
${EVOTING_INFRASTRUCTURE_HOME}/scripts/prepare-pc-verifier.sh "${DIR}"

log "Computers are now ready to perform an end-to-end test. Please find it under $DIR."
