#!/usr/bin/env bash
#
# (c) Copyright 2024 Swiss Post Ltd.
#
#

# Exit if any line failed
set -e

# Global variables.
PC_NAME="PC-ONLINE"

# Secure Data Manager folders.
SDM="secure-data-manager"
SDM_WORKSPACE="SDM-workspace"
SDM_OUTPUT="SDM-Output"
VP_CONFIGURATION="voter-portal-configuration"

DEBUG_CONFIG=''
DIR=''
SECURE_DATA_MANAGER_PACKAGE=''
SEED=''
SETTINGS_JSON=''
VOTER_PORTAL_CONFIGURATION=''
STOP_CONTAINER=false
CREATE_SHORTCUTS=false
SKIP_UNZIP_SDM=false
SKIP_DELETE_UNZIP_SDM=false
HA_PROXY_PORT=''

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

  if [ -z "$VOTER_PORTAL_CONFIGURATION" ]; then
      error "--voter-portal-configuration [DIRECTORY] option is expected. See --help for more information."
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
        powershell -Command "New-Item -ItemType SymbolicLink -Path \"$SYMBOLIC_LINK\" -Target \"$PC_ONLINE_SDM/SecureDataManager.exe\"" > /dev/null 2>&1;

        info "You can now run $SYMBOLIC_LINK."
        return
      else
        warn "This script does not seem to be running with administrative privileges. Shortcut will NOT be created."
      fi
    else
      warn "This script does not seem to be running on Windows. Shortcut will NOT be created."
    fi
  fi
  info "You can now run $PC_ONLINE_SDM/SecureDataManager.exe."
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

  PC_ONLINE_WORKSPACE="$PC_ONLINE_SEED/$SDM_WORKSPACE"
  mkdir -p "$PC_ONLINE_WORKSPACE"

  PC_ONLINE_OUTPUT="$PC_ONLINE_SEED/$SDM_OUTPUT"
  mkdir -p "$PC_ONLINE_OUTPUT"

  PC_ONLINE_SDM="$PC_ONLINE/$SDM"
  cp -R "$DIR_SDM" "$PC_ONLINE"

  if [[ "$(uname -s)" == "Darwin" ]]; then
    cp "$DEBUG_CONFIG" "$PC_ONLINE_SDM/SecureDataManager.app/Contents/Resources/app/electron"
    cp "$SETTINGS_JSON" "$PC_ONLINE_SDM/SecureDataManager.app/Contents/Resources/app/electron"
    PC_ONLINE_SETTINGS_FILE="$PC_ONLINE_SDM/SecureDataManager.app/Contents/Resources/app/electron/settings.json"
  else
    cp "$DEBUG_CONFIG" "$PC_ONLINE_SDM/resources/app/electron"
    cp "$SETTINGS_JSON" "$PC_ONLINE_SDM/resources/app/electron"
    PC_ONLINE_SETTINGS_FILE="$PC_ONLINE_SDM/resources/app/electron/settings.json"
  fi

  PC_ONLINE_VP_CONFIGURATION="$PC_ONLINE/$VP_CONFIGURATION"
  mkdir "$PC_ONLINE_VP_CONFIGURATION"
  cp -R "$VOTER_PORTAL_CONFIGURATION/." "$PC_ONLINE_VP_CONFIGURATION"

  if [[ "$(uname -s)" == "Darwin" ]]; then
    sed -i '' -e "s#\"value\": \"OUTPUT_PATH_TO_REPLACE\"#\"value\": \"$(path2win $PC_ONLINE_OUTPUT)\"#" "$PC_ONLINE_SETTINGS_FILE"
    sed -i '' -e "s#\"value\": \"ONLINE_WORKSPACE_TO_REPLACE\"#\"value\": \"$(path2win $PC_ONLINE_WORKSPACE)\"#" "$PC_ONLINE_SETTINGS_FILE"
    sed -i '' -e "s#\"value\": \"ONLINE_VP_CONFIGURATION_TO_REPLACE\"#\"value\": \"$(path2win $PC_ONLINE_VP_CONFIGURATION)\"#" "$PC_ONLINE_SETTINGS_FILE"
  else
    sed -i -e "s#\"value\": \"OUTPUT_PATH_TO_REPLACE\"#\"value\": \"$(path2win $PC_ONLINE_OUTPUT)\"#" "$PC_ONLINE_SETTINGS_FILE"
    sed -i -e "s#\"value\": \"ONLINE_WORKSPACE_TO_REPLACE\"#\"value\": \"$(path2win $PC_ONLINE_WORKSPACE)\"#" "$PC_ONLINE_SETTINGS_FILE"
    sed -i -e "s#\"value\": \"ONLINE_VP_CONFIGURATION_TO_REPLACE\"#\"value\": \"$(path2win $PC_ONLINE_VP_CONFIGURATION)\"#" "$PC_ONLINE_SETTINGS_FILE"
  fi

  if [ -n "$HA_PROXY_PORT" ]; then
    sed -i "s#localhost:7000#localhost:$HA_PROXY_PORT#" "$PC_ONLINE_SETTINGS_FILE"
    sed -i "s#localhost:8016#localhost:$HA_PROXY_PORT#" "$PC_ONLINE_SETTINGS_FILE"
  fi

  if [ "$SKIP_DELETE_UNZIP_SDM" = false ] ; then
    info "Removing originally extracted Secure Data Manager package..."
    rm -rf "$DIR_SDM"
  fi

  if [ "$STOP_CONTAINER" = true ] ; then
    # Stop Secure Data Manager dockerized instance if exist.
    info "Stopping Docker Secure Data Manager online..."
    kubectl -n local scale --replicas=0 deployment/secure-data-manager-online > /dev/null 2>&1 || true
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
    --voter-portal-configuration)
      VOTER_PORTAL_CONFIGURATION=$(path2msys "$2")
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
    --ha-proxy-port)
      HA_PROXY_PORT="$2"
      shift
      shift
      ;;
    -h|--help)
      echo "Usage: prepare-pc-online.sh [OPTIONS]"
      echo "Prepare the online PC. The script will initiate the needed folders for executing:"
      echo -e '\t - the Secure Data Manager'
      echo
      echo "Options:"
      echo -e '--debug-config [FILE] \t\t\t Provide the path to the debug configuration file to be used in the Secure Data Manager.'
      echo -e '--path [DIRECTORY] \t\t\t Provide the path to the target directory where the PC will be created.'
      echo -e '--secure-data-manager [FILE] \t\t Provide the path to the Secure Data Manager package file to be installed.'
      echo -e '--seed [STRING] \t\t\t Provide the seed string.'
      echo -e '--settings [FILE] \t\t\t Provide the path to the settings file to be used in the Secure Data Manager.'
      echo -e '--voter-portal-configuration [DIRECTORY] Provide the path to the voter portal configuration directory.'
      echo -e '--stop-container \t\t\t Optional: stop the Secure Data Manager online container.'
      echo -e '--create-shortcuts \t\t\t Optional: create shortcuts for the applications in provided path directory.'
      echo -e '--skip-unzip-sdm \t\t\t Optional: skip the unzip of the Secure Data Manager package.'
      echo -e '--skip-delete-unzip-sdm \t\t Optional: skip the deletion of the unzipped Secure Data Manager package.'
      echo -e '--ha-proxy-port \t\t\t Optional: replace all cluster ports with the ha-proxy port.'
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

PC_ONLINE="$DIR/$PC_NAME"

# Prepare target directory (exist or create, is empty)
if [ -d "$DIR" ]
then
	if [ -d "$PC_ONLINE" ]; then
     error "$PC_ONLINE already exists. Consider removing it before retrying. Exiting."
     exit 1
	fi
else
  mkdir -p "$DIR"
	info "Directory $DIR created."
fi

info "Creating $PC_ONLINE..."
mkdir "$PC_ONLINE"

PC_ONLINE_SEED="$PC_ONLINE/$SEED"
mkdir "$PC_ONLINE_SEED"

prepare_secure_data_manager
