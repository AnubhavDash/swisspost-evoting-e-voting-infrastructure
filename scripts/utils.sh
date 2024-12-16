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
            rm -rf "$DIR"
            ;;
        *)
            error "Exiting without deleting. Consider deleting the content manually it before retrying."
            exit 1
            ;;
    esac
}

path2msys() {
  case "$(uname -s)" in
      Darwin|Linux)
        echo "$1"
        ;;
      CYGWIN*|MINGW32*|MINGW64*|MSYS*)
        echo "$(cygpath.exe --mixed -a $1)"
        ;;
      *)
        echo "Unknown system."
        exit 1
        ;;
    esac
}

path2win() {
  case "$(uname -s)" in
      Linux)
        echo "$(echo "$1" | sed 's|/mnt/\([a-z]\)|\U\1:|')"
        ;;
      Darwin)
        echo "Not implemented yet"
        exit 1
        ;;
      CYGWIN*|MINGW32*|MINGW64*|MSYS*)
        echo "$1"
        ;;
      *)
        echo "Unknown system."
        exit 1
        ;;
    esac
}

absolutePath(){
  if [[ "$OSTYPE" == "darwin"* ]]; then
      ABSOLUTE_PATH="realpath"
  elif [[ "$OSTYPE" == "msys" || "$OSTYPE" == "win32" ]]; then
      ABSOLUTE_PATH="cygpath.exe --mixed -a"
  else
      echo "Unsupported operating system."
      exit 1
  fi
}