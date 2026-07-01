#!/usr/bin/env bash
#
# (c) Copyright 2026 Swiss Post Ltd.
#

set -o errexit

# Import utils.sh in a way that it works independently of the filesystem and the shell.
source "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd | sed -E 's|(.*?/end-to-end).*|\1/shared/utils.sh|')"

# Rewrite the env var path to be compatible with the script.
EVOTING_HOME=$(buildOsPathToScriptPath "$EVOTING_HOME")
EVOTING_INFRASTRUCTURE_HOME=$(buildOsPathToScriptPath "$EVOTING_INFRASTRUCTURE_HOME")

DEPLOY_GATLING=false
DEPLOY_LANDING_PAGE=false
DEPLOY_VCM=false
EVOTING_BASE_JAVA_DOCKERFILE=""
EVOTING_BASE_APACHE_DOCKERFILE=""
VCM_BASE_JAVA_DOCKERFILE=""

while [[ $# -gt 0 ]]; do
  case $1 in
    -jd|--java-dockerfile)
      EVOTING_BASE_JAVA_DOCKERFILE="$2"
      shift 2
      ;;
    -ad|--apache-dockerfile)
      EVOTING_BASE_APACHE_DOCKERFILE="$2"
      shift 2
      ;;
    -vcm-jd|--vcm-java-dockerfile)
      VCM_BASE_JAVA_DOCKERFILE="$2"
      shift 2
      ;;
    -g|--with-gatling)
      DEPLOY_GATLING=true
      shift
      ;;
    -lp|--with-landing-page)
      DEPLOY_LANDING_PAGE=true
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
      echo -e '-jd, --java-dockerfile <path> \t\tOptional: Override the e-voting base-java Dockerfile path.'
      echo -e '-ad, --apache-dockerfile <path> \tOptional: Override the e-voting base-apache Dockerfile path.'
      echo -e '-vcm-jd, --vcm-java-dockerfile <path> \tOptional: Override the VCM base-java Dockerfile path.'
      echo -e '-g, --with-gatling \t\t\tOptional: build and push the Gatling as well.'
      echo -e '-lp, --with-landing-page \t\tOptional: build and push the landing page as well.'
      echo -e '-v, --with-vcm \t\t\t\tOptional: build and push the VCM as well.'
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

info "Building docker images and pushing to local repository"

PROJECT_VERSION=$(grep -m 1 '<version>' ${EVOTING_HOME}/pom.xml | sed 's/.*<version>\(.*\)<\/version>.*/\1/')
export PROJECT_VERSION

# Build e-voting base images
JAVA_DOCKERFILE=${EVOTING_BASE_JAVA_DOCKERFILE:-$EVOTING_HOME/base-images/external/java.dockerfile}
docker build \
  --build-arg DOCKER_REGISTRY=${DOCKER_REGISTRY} \
  -t ${DOCKER_REGISTRY}e-voting/e-voting-base-java:${PROJECT_VERSION} \
  -f $JAVA_DOCKERFILE $EVOTING_HOME/security/linux/

APACHE_DOCKERFILE=${EVOTING_BASE_APACHE_DOCKERFILE:-$EVOTING_HOME/base-images/shared/apache.dockerfile}
docker build \
  -t ${DOCKER_REGISTRY}e-voting/e-voting-base-apache:${PROJECT_VERSION} \
  -f $APACHE_DOCKERFILE $EVOTING_HOME/base-images/

# VOTING SERVER
docker build \
  --build-arg DOCKER_REGISTRY=${DOCKER_REGISTRY} \
  --build-arg PROJECT_VERSION="${PROJECT_VERSION}" \
  -t ${DOCKER_REGISTRY_LOCAL}e-voting/voting-server:${PROJECT_VERSION} \
  -f $EVOTING_HOME/voting-server/Dockerfile $EVOTING_HOME/voting-server/ && \
docker push ${DOCKER_REGISTRY_LOCAL}e-voting/voting-server:${PROJECT_VERSION} &

# VOTER PORTAL
docker build \
  --build-arg DOCKER_REGISTRY=${DOCKER_REGISTRY} \
  --build-arg PROJECT_VERSION="${PROJECT_VERSION}" \
  -t ${DOCKER_REGISTRY_LOCAL}e-voting/voter-portal:${PROJECT_VERSION} \
  -f $EVOTING_HOME/voter-portal/apps/voter-portal/Dockerfile $EVOTING_HOME/voter-portal/target/dist/apps/voter-portal/ && \
docker push ${DOCKER_REGISTRY_LOCAL}e-voting/voter-portal:${PROJECT_VERSION} &

# SDM BACKEND
docker build \
  --build-arg DOCKER_REGISTRY=${DOCKER_REGISTRY} \
  --build-arg PROJECT_VERSION="${PROJECT_VERSION}" \
  -t ${DOCKER_REGISTRY_LOCAL}e-voting/secure-data-manager-backend:${PROJECT_VERSION} \
  -f $EVOTING_HOME/secure-data-manager/Dockerfile $EVOTING_HOME/secure-data-manager/ && \
docker push ${DOCKER_REGISTRY_LOCAL}e-voting/secure-data-manager-backend:${PROJECT_VERSION} &

# CONTROL COMPONENT
docker build \
  --build-arg DOCKER_REGISTRY=${DOCKER_REGISTRY} \
  --build-arg PROJECT_VERSION="${PROJECT_VERSION}" \
  -t ${DOCKER_REGISTRY_LOCAL}e-voting/control-component:${PROJECT_VERSION} \
  -f $EVOTING_HOME/control-component/Dockerfile $EVOTING_HOME/control-component/ && \
docker push ${DOCKER_REGISTRY_LOCAL}e-voting/control-component:${PROJECT_VERSION} &

# DATABASE
docker build \
  -t ${DOCKER_REGISTRY_LOCAL}e-voting/database:${PROJECT_VERSION} \
  -f $EVOTING_INFRASTRUCTURE_HOME/database-image/database-image.dockerfile $EVOTING_INFRASTRUCTURE_HOME/database-image/ && \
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

# LANDING PAGE
if [ "$DEPLOY_LANDING_PAGE" = true ]; then
docker build \
  --build-arg DOCKER_REGISTRY=${DOCKER_REGISTRY} \
  --build-arg PROJECT_VERSION="${PROJECT_VERSION}" \
  -t ${DOCKER_REGISTRY_LOCAL}e-voting/landing-page:${PROJECT_VERSION} \
  -f $EVOTING_HOME/voter-portal/apps/landing-page/Dockerfile $EVOTING_HOME/voter-portal/target/dist/apps/landing-page/ && \
docker push ${DOCKER_REGISTRY_LOCAL}e-voting/landing-page:${PROJECT_VERSION} &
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

  # Build Voting Card Manager base-java image
  VCM_JAVA_DOCKERFILE=${VCM_BASE_JAVA_DOCKERFILE:-$VCM_HOME/base-images/internal/java.dockerfile}
  docker build \
    --build-arg DOCKER_REGISTRY=${DOCKER_REGISTRY} \
    -t ${DOCKER_REGISTRY}e-voting/voting-card-manager-base-java:${VCM_VERSION} \
    -f $VCM_JAVA_DOCKERFILE $VCM_HOME/security/linux/

  docker build \
    --build-arg DOCKER_REGISTRY=${DOCKER_REGISTRY} \
    --build-arg PROJECT_VERSION=${VCM_VERSION} \
    -t ${DOCKER_REGISTRY_LOCAL}e-voting/voting-card-manager-app:${VCM_VERSION} \
    -f $VCM_HOME/voting-card-manager-app/Dockerfile $VCM_HOME/voting-card-manager-app/ && \
  docker push ${DOCKER_REGISTRY_LOCAL}e-voting/voting-card-manager-app:${VCM_VERSION}

  docker build \
    --build-arg DOCKER_REGISTRY=${DOCKER_REGISTRY} \
    --build-arg PROJECT_VERSION=${VCM_VERSION} \
    -t ${DOCKER_REGISTRY_LOCAL}e-voting/voting-card-manager-iam:${VCM_VERSION} \
    -f $VCM_HOME/voting-card-manager-iam/Dockerfile $VCM_HOME/voting-card-manager-iam/ && \
  docker push ${DOCKER_REGISTRY_LOCAL}e-voting/voting-card-manager-iam:${VCM_VERSION}
fi

wait
