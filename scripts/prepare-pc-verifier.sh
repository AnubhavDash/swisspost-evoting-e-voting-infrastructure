#!/usr/bin/env bash
#
# (c) Copyright 2024 Swiss Post Ltd.
#
#
# Script to create the verifier PC to test the verification process in a situation closer to production.
# The script will initiate the needed folders for executing:
# - the Verifier.
#
# Usage:
# - ./prepare-pc-verifier.sh <path_to_target_directory>
#
# Pre-requisites:
# - The VERIFIER_HOME environment variable must be set.
# - The EVOTING_INFRASTRUCTURE_HOME environment variable must be set.
#

# Exit if any line failed
set -e

DIR=$(cygpath.exe --mixed -a "$1")
V_HOME=$(cygpath.exe --mixed -a "$VERIFIER_HOME")

DIRECT_TRUST="direct-trust"
VERIFIER="verifier"
WORKSPACE="workspace"
PC_NAME="PC-VERIFIER"
PC_VERIFIER="$DIR/$PC_NAME"

# Function to echo with current timestamp.
log() {
    echo "[$(date +"%T")] $1"
}

prepare_verifier() {

  # Validate the Verifier assembly is present
  if compgen -G "$V_HOME/verifier-assembly/target/verifier-assembly-*.zip" > /dev/null; then
    log "Verifier assembly found."
  else
    log "WARN: Impossible to find the assembled Verifier. Please run the Verifier assembly to be able to install the Verifier in ${PC_NAME}. Ignoring."
    exit 0
  fi

  # Unzip verifier
  DIR_VERIFIER="$DIR/$VERIFIER"
  mkdir "$DIR_VERIFIER"

  log "Starting extraction of Verifier. This may take a while."
  unzip -o "$V_HOME/verifier-assembly/target/verifier-assembly-*.zip" -d "$DIR_VERIFIER" > /dev/null
  log "Extraction finished."

  PC_VERIFIER_WORKSPACE="$PC_VERIFIER/$WORKSPACE"
  mkdir -p "$PC_VERIFIER_WORKSPACE"

  PC_VERIFIER_DIRECT_TRUST="$PC_VERIFIER/$DIRECT_TRUST"
  mkdir -p "$PC_VERIFIER_DIRECT_TRUST"
  cp -R "$EVOTING_INFRASTRUCTURE_HOME/testdata/verifier/direct-trust/." "$PC_VERIFIER_DIRECT_TRUST"

  PC_VERIFIER_VERIFIER="$PC_VERIFIER/$VERIFIER"
  cp -R "$DIR_VERIFIER" "$PC_VERIFIER"

  PC_VERIFIER_APPLICATION_PROPERTIES_FILE="$PC_VERIFIER_VERIFIER/resources/application.properties"
  sed -i 's|import\.zip\.decryption\.password=|import\.zip\.decryption\.password=LongPassword_Encryption1|g' "$PC_VERIFIER_APPLICATION_PROPERTIES_FILE"
  sed -i "s|^#dataset\.unzip\.location=$|dataset\.unzip\.location=${PC_VERIFIER_WORKSPACE}|g" "$PC_VERIFIER_APPLICATION_PROPERTIES_FILE"
  PC_VERIFIER_DIRECT_TRUST_PATH="$PC_VERIFIER_DIRECT_TRUST/signing_keystore_verifier.p12"
  PC_VERIFIER_DIRECT_TRUST_PWD_PATH="$PC_VERIFIER_DIRECT_TRUST/signing_pw_verifier.txt"
  sed -i "s|./direct-trust/public_keys_keystore_verifier\.p12|${PC_VERIFIER_DIRECT_TRUST_PATH}|g" "$PC_VERIFIER_APPLICATION_PROPERTIES_FILE"
  sed -i "s|./direct-trust/public_keys_keystore_verifier_pw\.txt|${PC_VERIFIER_DIRECT_TRUST_PWD_PATH}|g" "$PC_VERIFIER_APPLICATION_PROPERTIES_FILE"

  log "Removing originally extracted Verifier assembly..."
  rm -rf "$DIR_VERIFIER"

  log "You can now run $PC_VERIFIER_VERIFIER/Verifier.exe application."
}

# Prepare target directory (exist or create, is empty)
if [ -d "$DIR" ]
then
	if [ -d "$PC_VERIFIER" ]; then
    log "$PC_VERIFIER already exists. Consider removing it before retrying. Exiting."
    exit 1
	fi
else
  mkdir -p "$DIR"
	log "Directory $DIR created."
fi

############
### Main ###
############

log "Creating $PC_VERIFIER..."
mkdir "$PC_VERIFIER"

prepare_verifier
