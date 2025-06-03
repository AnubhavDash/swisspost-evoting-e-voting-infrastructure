#!/usr/bin/env bash
#
# (c) Copyright 2025 Swiss Post Ltd.
#

# Script to setup the docker dev environment for an end to end.
#

set -o errexit

source "$EVOTING_INFRASTRUCTURE_HOME"/scripts/utils.sh

##########################
########## Main ##########
##########################

PREPARE_E2E_K8S_OPTIONS=""

declare -a repos=("$EVOTING_INFRASTRUCTURE_HOME" "$EVOTING_TESTDATA_HOME" "$EVOTING_HOME" "$DATA_INTEGRATION_SERVICE_HOME" "$VERIFIER_HOME")

read -p "Do you want to deploy VCM? [y/N]: " response
if [[ "$response" =~ ^([yY]|[yY][eE][sS])$ ]]; then
    repos+=("$VCM_HOME")
    PREPARE_E2E_K8S_OPTIONS+=" --with-vcm"
fi

ENVIRONMENT=""
read -p "Do you want to deploy the local or the local-lite environment? [l/ll] (empty or unknown answer falls back on local): " response
case "$response" in
  l)
      ENVIRONMENT="local"
      ;;
  ll)
      ENVIRONMENT="local-lite"
      ;;
  *)
      ENVIRONMENT="local"
;;
esac

PREPARE_E2E_K8S_OPTIONS+=" --environment $ENVIRONMENT"

info "The environment is set to ${BLUE}${ENVIRONMENT}${RESET}."

info "Sync repositories with remote."

for GIT_REPOS_PATH in "${repos[@]}"
do
  git -C $GIT_REPOS_PATH fetch --quiet
done

info "Check the git repositories that will be used..."

USER_MUST_CHECK_REPOS=false
for GIT_REPOS_PATH in "${repos[@]}"
do
  REPOS_NAME=$(basename $GIT_REPOS_PATH)
  BRANCH_NAME=$(git -C $GIT_REPOS_PATH rev-parse --abbrev-ref HEAD)
  TAG_NAME=$(git -C $GIT_REPOS_PATH describe --tags --exact-match 2>/dev/null || true)

  if [ -n "$TAG_NAME" ]; then
    info "The repository ${BLUE}$REPOS_NAME${RESET} is on the tag 🔖 ${BLUE}$TAG_NAME${RESET}."
  else
    info "The repository ${BLUE}$REPOS_NAME${RESET} is on the branch ${BLUE}$BRANCH_NAME${RESET}."

    if [[ "$BRANCH_NAME" != "develop" && "$BRANCH_NAME" != "master" ]]; then
      warn "A custom branch is used."
      USER_MUST_CHECK_REPOS=1
    fi

    if git rev-parse @{u} > /dev/null 2>&1 && [ $(git -C $GIT_REPOS_PATH rev-list --left-right --count origin/$BRANCH_NAME...HEAD | awk '{print $1 + $2}') -ne 0 ]; then
      warn "The local branch is not in sync with the remote"
      USER_MUST_CHECK_REPOS=1
    fi
  fi
done
if [ USER_MUST_CHECK_REPOS != 0 ]; then
    read -p "Please confirm by pressing any key..." -n 1 -r
fi

PREPARE_E2E_K8S_OPTIONS=$(echo "$PREPARE_E2E_K8S_OPTIONS" | xargs)

$(buildOsPathToScriptPath "$EVOTING_INFRASTRUCTURE_HOME")/kubernetes/local/prepare-e2e-k8s.sh $PREPARE_E2E_K8S_OPTIONS

info "The kubernetes cluster is ready".

read -p "Do you want to prepare the local computers? [y/N]: " response
case "$response" in
    [yY]|[yY][eE][sS])
        info "Preparing $COMPUTERS folder. Please wait..."
        $(buildOsPathToScriptPath "$EVOTING_INFRASTRUCTURE_HOME")/scripts/prepare-computers-e2e.sh
        ;;
    *)
        info "Do not create the local computers"
        ;;
esac

info "End-to-end environment of e-voting ready!"
