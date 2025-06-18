#!/usr/bin/env bash
#
# (c) Copyright 2025 Swiss Post Ltd.
#

set -o errexit

# Import utils.sh in a way that it works independently of the filesystem and the shell.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd | sed -E 's|(.*?/end-to-end).*|\1/shared/utils.sh|')"

# Rewrite the env var path to be compatible with the script.
EVOTING_HOME=$(buildOsPathToScriptPath "$EVOTING_HOME")
EVOTING_INFRASTRUCTURE_HOME=$(buildOsPathToScriptPath "$EVOTING_INFRASTRUCTURE_HOME")

getEvotingVersion3Digits() {
  local evotingVersion4Digits=$1
  local regex="^([0-9]+\.[0-9]+\.[0-9]+)"

  if [[ $evotingVersion4Digits =~ $regex ]]; then
    echo "${BASH_REMATCH[1]}"
  fi
}

DEPLOY_GATLING=false
DEPLOY_VCM=false

while [[ $# -gt 0 ]]; do
  case $1 in
    -g|--with-gatling)
      DEPLOY_GATLING=true
      shift
      ;;
    -v|--with-vcm)
      DEPLOY_VCM=true
      shift
      ;;
    -h|--help)
      echo "Usage: prepare-images.sh [OPTIONS]"
      echo "Builds and push the Docker images to the local registry."
      echo
      echo "Options:"
      echo -e '-g, --with-gatling \t\t Optional: build and push the Gatling as well.'
      echo -e '-v, --with-vcm \t\t Optional: build and push the VCM as well.'
      echo
      exit 0
      ;;
    *)
      error "Unknown option $1"
      exit 1
      ;;
  esac
done


sh "$EVOTING_INFRASTRUCTURE_HOME"/end-to-end/shared/start-registry.sh

sh "$EVOTING_INFRASTRUCTURE_HOME"/end-to-end/shared/haproxy/install-haproxy-controller.sh

# get the k8s ha-proxy port if any
HA_PROXY_PORT=$(kubectl get svc --namespace=haproxy-controller -o=jsonpath='{.items[0].spec.ports[?(@.port==80)].nodePort}' 2>/dev/null || echo "")

info "Building docker images and pushing to local repository"

PROJECT_VERSION=$(mvn help:evaluate -s $EVOTING_HOME/.mvn/settings.xml -Dexpression=project.version -q -DforceStdout -f $EVOTING_HOME/pom.xml)
export PROJECT_VERSION
EVOTING_VERSION=$(getEvotingVersion3Digits "$PROJECT_VERSION")
export EVOTING_VERSION

docker pull ${DOCKER_REGISTRY}e-voting/base-java:"$EVOTING_VERSION" &
docker pull ${DOCKER_REGISTRY}e-voting/base-apache:"$EVOTING_VERSION" &

wait

# VOTING SERVER
docker build \
  --build-arg DOCKER_REGISTRY=${DOCKER_REGISTRY} \
  --build-arg EVOTING_VERSION="${EVOTING_VERSION}" \
  -t ${DOCKER_REGISTRY_LOCAL}e-voting/voting-server:${PROJECT_VERSION} \
  -f $EVOTING_HOME/voting-server/Dockerfile $EVOTING_HOME/voting-server/ && \
docker push ${DOCKER_REGISTRY_LOCAL}e-voting/voting-server:${PROJECT_VERSION} &

# VOTER PORTAL
docker build \
  --build-arg DOCKER_REGISTRY=${DOCKER_REGISTRY} \
  --build-arg EVOTING_VERSION="${EVOTING_VERSION}" \
  -t ${DOCKER_REGISTRY_LOCAL}e-voting/voter-portal:${PROJECT_VERSION} \
  -f $EVOTING_HOME/voter-portal/apps/voter-portal/Dockerfile $EVOTING_HOME/voter-portal/target/dist/apps/voter-portal/ && \
docker push ${DOCKER_REGISTRY_LOCAL}e-voting/voter-portal:${PROJECT_VERSION} &

# SDM BACKEND
docker build \
  --build-arg DOCKER_REGISTRY=${DOCKER_REGISTRY} \
  --build-arg EVOTING_VERSION="${EVOTING_VERSION}" \
  -t ${DOCKER_REGISTRY_LOCAL}e-voting/secure-data-manager-backend:${PROJECT_VERSION} \
  -f $EVOTING_HOME/secure-data-manager/Dockerfile $EVOTING_HOME/secure-data-manager/ && \
docker push ${DOCKER_REGISTRY_LOCAL}e-voting/secure-data-manager-backend:${PROJECT_VERSION} &

# CONTROL COMPONENT
docker build \
  --build-arg DOCKER_REGISTRY=${DOCKER_REGISTRY} \
  --build-arg EVOTING_VERSION="${EVOTING_VERSION}" \
  -t ${DOCKER_REGISTRY_LOCAL}e-voting/control-component:${PROJECT_VERSION} \
  -f $EVOTING_HOME/control-component/Dockerfile $EVOTING_HOME/control-component/ && \
docker push ${DOCKER_REGISTRY_LOCAL}e-voting/control-component:${PROJECT_VERSION} &

# DATABASE
docker build \
  -t ${DOCKER_REGISTRY_LOCAL}e-voting/database:${PROJECT_VERSION} \
  -f $EVOTING_INFRASTRUCTURE_HOME/database-image/Dockerfile $EVOTING_INFRASTRUCTURE_HOME/database-image/ && \
docker push ${DOCKER_REGISTRY_LOCAL}e-voting/database:${PROJECT_VERSION} &

# GATLING
if [ "$DEPLOY_GATLING" = true ]; then
  docker build \
    --build-arg https_proxy="http://host.docker.internal:3128" \
    --build-arg DOCKER_REGISTRY=${DOCKER_REGISTRY} \
    -t ${DOCKER_REGISTRY_LOCAL}e-voting/gatling:${PROJECT_VERSION} \
    -f $EVOTING_HOME/end-to-end/Dockerfile $EVOTING_HOME/end-to-end/ && \
  docker push ${DOCKER_REGISTRY_LOCAL}e-voting/gatling:${PROJECT_VERSION} &
fi

# MESSAGE BROKER
docker build \
  --build-arg DOCKER_REGISTRY=${DOCKER_REGISTRY} \
  -t ${DOCKER_REGISTRY_LOCAL}e-voting/message-broker:${PROJECT_VERSION} \
  -f $EVOTING_HOME/message-broker/Dockerfile $EVOTING_HOME/message-broker/ && \
docker push ${DOCKER_REGISTRY_LOCAL}e-voting/message-broker:${PROJECT_VERSION} &

# VOTING CARD MANAGER
if [ "$DEPLOY_VCM" = true ]; then
  export VCM_VERSION=$(mvn help:evaluate -s $VCM_HOME/.mvn/settings.xml -Dexpression=project.version -q -DforceStdout -f $VCM_HOME/pom.xml)

  docker build \
    --build-arg DOCKER_REGISTRY=${DOCKER_REGISTRY} \
    --build-arg EVOTING_VERSION=${EVOTING_VERSION} \
    -t ${DOCKER_REGISTRY_LOCAL}e-voting/voting-card-manager-app:${VCM_VERSION} \
    -f $VCM_HOME/voting-card-manager-app/Dockerfile $VCM_HOME/voting-card-manager-app/ && \
  docker push ${DOCKER_REGISTRY_LOCAL}e-voting/voting-card-manager-app:${VCM_VERSION}

  docker build \
    --build-arg DOCKER_REGISTRY=${DOCKER_REGISTRY} \
    --build-arg EVOTING_VERSION=${EVOTING_VERSION} \
    -t ${DOCKER_REGISTRY_LOCAL}e-voting/voting-card-manager-iam:${VCM_VERSION} \
    -f $VCM_HOME/voting-card-manager-iam/Dockerfile $VCM_HOME/voting-card-manager-iam/ && \
  docker push ${DOCKER_REGISTRY_LOCAL}e-voting/voting-card-manager-iam:${VCM_VERSION}
fi

wait
