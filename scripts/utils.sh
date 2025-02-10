#!/bin/bash
#
# (c) Copyright 2024 Swiss Post Ltd.
#
#

# Define color codes
RED='\033[0;31m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
GREY='\033[0;90m'
RESET='\033[0m'  # Reset text formatting

info() {
    echo -e "${GREY}$(date +"%T")${RESET} [${BLUE}INFO${RESET}] $1"
}

warn() {
    echo -e "${GREY}$(date +"%T")${RESET} [${YELLOW}WARN${RESET}] $1${RESET}"
}

error() {
    echo -e "${RED}$(date +"%T") [ERROR] $1${RESET}"
}

open_explorer() {
  (CURRENT_DIR=$(pwd)
  cd "${DIR}" || exit 1

  if [[ "$OSTYPE" == "darwin"* ]]; then open .
  elif [[ "$OSTYPE" == "msys" || "$OSTYPE" == "win32" ]]; then explorer .
  else echo "Unsupported operating system." >&2
  fi

  cd "${CURRENT_DIR}")  || exit 1 &
}

# Function to prompt the user for deletion
prompt_for_deletion() {
    read -p "$DIR already exists and is not empty. Do you want to delete it? [y/n]: " response
    case "$response" in
        [yY]|[yY][eE][sS])
            info "Deleting content..."
            $(cd "$DIR" && rm -rf * )
            ;;
        *)
            error "Exiting without deleting. Consider deleting the content manually it before retrying."
            exit 1
            ;;
    esac
}

# Convert a path from your build OS to a path compatible with the build scripts (mysys format).
#
# - On a Windows platform, your environment variables for HOMES may be in Windows format and need to be adapted.
# - On a macOS platform, the path must be enforced to be absolute.
# - On a WSL Linux, nothing needs to be done.
buildOsPathToScriptPath() {
  local path="$1"

  # Otherwise, process the path normally based on the operating system.
  case "$(uname -s)" in
    Darwin)
      # If the path contains a wildcard (*), return it as-is without conversion.
      if [[ "$path" == *"*"* ]]; then
        echo "$path"
      else
        echo "$(realpath "$path")"  # Convert to absolute path on macOS.
      fi
      ;;
    Linux)
      echo "$path"  # Return the path as-is on Linux.
      ;;
    CYGWIN*|MINGW32*|MINGW64*|MSYS*)
      echo "$(cygpath.exe --mixed -a "$path")"  # Convert to mixed format (Windows-style) on Cygwin/MinGW/MSYS.
      ;;
    *)
      echo "Unknown system."
      exit 1
      ;;
  esac
}

# Convert a path from the build scripts (mysys format) to a path that the execution OS can understand.
#
# - On a Windows and OSX the mysys format is compatible, so nothing to do
# - On a wsl linux, we need to change the mount path by the disk itself.
scriptPathToExecutionOsPath() {
  case "$(uname -s)" in
      Linux)
        echo "$(echo "$1" | sed 's|/mnt/\([a-z]\)|\U\1:|')"
        ;;
      Darwin|CYGWIN*|MINGW32*|MINGW64*|MSYS*)
        echo "$1"
        ;;
      *)
        echo "Unknown system."
        exit 1
        ;;
    esac
}

# Convert a path related to the sdm application (mysys format) into an OSX application path (mysys format).
#
# OSX need the app to have a special bundled structure to be able to run it.
compatibleSdmAppPath() {
  case "$(uname -s)" in
      Darwin)
        echo "$(echo "$1" | sed 's|/resources/|/SecureDataManager.app/Contents/Resources/|')"
        ;;
      Linux|CYGWIN*|MINGW32*|MINGW64*|MSYS*)
        echo "$1"
        ;;
      *)
        echo "Unknown system."
        ;;
    esac

}

# Use a custom sed depending on th OS (because of OSX)
_sed() {
  if [[ "$(uname -s)" == "Darwin" ]]; then
    sed -i '' "$@"
  else
    sed -i "$@"
  fi
}
