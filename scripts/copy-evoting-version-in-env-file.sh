#!/usr/bin/env bash
#
# Copyright 2021 by Swiss Post, Information Technology Services
#
#

set -o errexit

OPTIONAL_SETTINGS="$*"

set_evoting_version() {
  EVOTING_VERSION=$(mvn help:evaluate ${OPTIONAL_SETTINGS} -Dexpression=project.version -q -DforceStdout -f $EVOTING_HOME/pom.xml)
  sed -i -r "s/^(EVOTING_VERSION=).*/\1${EVOTING_VERSION}/" "$EVOTING_INFRASTRUCTURE_HOME/docker-compose/.env"
}
set_evoting_version
