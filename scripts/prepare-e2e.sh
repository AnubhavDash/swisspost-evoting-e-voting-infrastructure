#!/usr/bin/env bash
#
# (c) Copyright 2024 Swiss Post Ltd.
#

# Script to setup the docker dev environment for an end to end.
#

set -o errexit

source "$EVOTING_INFRASTRUCTURE_HOME"/scripts/copy-evoting-version-in-env-file.sh

# Function to echo with current timestamp.
log() {
    echo "[$(date +"%T")] $1"
}

reset_test_data() {
  rm -rf "${EVOTING_INFRASTRUCTURE_HOME}"/docker-compose/testdata
  cp -r "${EVOTING_INFRASTRUCTURE_HOME}"/testdata "${EVOTING_INFRASTRUCTURE_HOME}"/docker-compose/testdata
  mkdir -p "$EVOTING_INFRASTRUCTURE_HOME"/docker-compose/testdata/message-broker
  find "$EVOTING_HOME/message-broker/" -type d -name "node*" -exec cp -r {}  "$EVOTING_INFRASTRUCTURE_HOME"/docker-compose/testdata/message-broker \;
}

rebuild_service_images() {
  log "Rebuilding docker services images. Please wait..."
  docker compose ${composeFileOptions} build --quiet
}

define_compose_file_options() {
  composeFileOptions="-f ${EVOTING_INFRASTRUCTURE_HOME}/docker-compose/docker-compose.common.yml -f ${EVOTING_INFRASTRUCTURE_HOME}/docker-compose/docker-compose.postgres.yml"
}

##########################
########## Main ##########
##########################

log "Resetting the test-data. Please wait..."
reset_test_data
define_compose_file_options
rebuild_service_images

log "Stopping all services if running. Please wait..."
docker compose ${composeFileOptions} stop
log "Creating and starting all services. Please wait..."
docker compose ${composeFileOptions} up -d --force-recreate

COMPUTERS='computers'
log "Preparing $COMPUTERS folder. Please wait..."
${EVOTING_INFRASTRUCTURE_HOME}/scripts/prepare-computers-e2e.sh --path "${COMPUTERS}"

log "End-to-end environment of e-voting ready!"

log "Starting to listen on docker container logs..."
docker compose ${composeFileOptions} logs --follow | grep --colour "SEVERE\|ERROR\|WARN"
