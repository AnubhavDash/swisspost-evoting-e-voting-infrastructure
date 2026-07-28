#!/bin/bash
#
# (c) Copyright 2025 Swiss Post Ltd.
#

set -m -e

# Main script

# Run the initialization of the DB (will be done once)
bash init.sh

# Start the server according the mode
case "$MODE" in
  primary|secondary|standalone)
    echo "Start as $MODE"
    bash /usr/local/bin/docker-ensure-initdb.sh
    echo "run the command 'postgres $@'"
    exec postgres "$@"
    ;;
  maintenance)
    tail -f /dev/null
    ;;
  *)
    echo "The mode is either undefined or not valid to start the server [mode=$MODE]."
    echo "Please set either to primary, secondary, standalone or maintenance."
    exit 1
    ;;
esac
