#!/usr/bin/env bash
#
# (c) Copyright 2024 Swiss Post Ltd.
#

# Script to setup the docker dev environment for an end to end.
#

set -o errexit

source "$EVOTING_INFRASTRUCTURE_HOME"/scripts/utils.sh

##########################
########## Main ##########
##########################

info "Check the git repositories that will be used..."

declare -a repos=("$EVOTING_INFRASTRUCTURE_HOME" "$EVOTING_TESTDATA_HOME" "$EVOTING_HOME" "$DATA_INTEGRATION_SERVICE_HOME" "$VERIFIER_HOME")
USER_MUST_CHECK_REPOS=false
for GIT_REPOS_PATH in "${repos[@]}"
do
  git -C $GIT_REPOS_PATH fetch >/dev/null
  REPOS_NAME=$(basename $GIT_REPOS_PATH)
  BRANCH_NAME=$(git -C $GIT_REPOS_PATH rev-parse --abbrev-ref HEAD)
  info "The repository ${BLUE}$REPOS_NAME${RESET} is on the branch ${BLUE}$BRANCH_NAME${RESET}."

  if [[ "$BRANCH_NAME" != "develop" || "$BRANCH_NAME" != "master" ]]; then
    warn "A custom branch is used."
    USER_MUST_CHECK_REPOS=1
  fi

  if [ $(git -C $GIT_REPOS_PATH rev-list --left-right --count origin/$BRANCH_NAME...HEAD | awk '{print $1 + $2}') -ne 0 ]; then
    warn "The local branch is not in sync with the remote"
    USER_MUST_CHECK_REPOS=1
  fi
done
if [ USER_MUST_CHECK_REPOS != 0 ]; then
    read -p "Please confirm by pressing any key..." -n 1 -r
fi

read -p "Do you want to deploy VCM? [y/n]: " response
case "$response" in
    [yY]|[yY][eE][sS])
        $(path2msys "$EVOTING_INFRASTRUCTURE_HOME")/kubernetes/local/prepare-e2e-k8s.sh -v
        ;;
    *)
        $(path2msys "$EVOTING_INFRASTRUCTURE_HOME")/kubernetes/local/prepare-e2e-k8s.sh
        ;;
esac

info The kuberetes cluster is ready.

read -p "Do you want to prepare the local computers? [y/n]: " response
case "$response" in
    [yY]|[yY][eE][sS])
        info "Preparing $COMPUTERS folder. Please wait..."
        $(path2msys "$EVOTING_INFRASTRUCTURE_HOME")/scripts/prepare-computers-e2e.sh
        ;;
    *)
        info "Do not create the local computers"
        ;;
esac

info "End-to-end environment of e-voting ready!"
