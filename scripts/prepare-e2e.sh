#!/usr/bin/env bash
#
# Copyright 2021 by Swiss Post, Information Technology Services
#
#

# Script to setup the docker dev environment for an end to end.
#

set -o errexit

source $EVOTING_INFRASTRUCTURE_HOME/scripts/copy-evoting-version-in-env-file.sh

reset_testdata() {
  rm -rf $EVOTING_INFRASTRUCTURE_HOME/docker-compose/testdata
  cp -r $EVOTING_INFRASTRUCTURE_HOME/testdata $EVOTING_INFRASTRUCTURE_HOME/docker-compose/testdata
}

# Arg 1: prompt
# Arg 2: yes action
# Arg 3: no action
confirm_operation() {
  if [ "$#" -ne 3 ]; then
    echo "$#"
    echo "Not enough arguments provided to confirm_operation."
    exit 1;
  fi
  echo -n "$1" "[y/N]"
  read -r input
  case "$input" in
    y | Y) bash -c "$2" ;;
    n | N | *) bash -c "$3"; exit 0 ;;
  esac
}

rebuild_service_images() {
  echo "Rebuilding docker services images"
  docker compose ${composeFileOptions} build
}

define_compose_file_options() {
  composeFileOptions="-f ${EVOTING_INFRASTRUCTURE_HOME}/docker-compose/docker-compose.common.yml -f ${EVOTING_INFRASTRUCTURE_HOME}/docker-compose/docker-compose.postgres.yml"
}

prepare_multiple_sdm() {
  echo "Unzipping secure-data-manager. Please wait..."

  cd ..

  rm -rf secure-data-manager*

  evoting_version=$(mvn help:evaluate -Dexpression=project.version -q -DforceStdout -f $EVOTING_HOME/pom.xml)
  SDM_LOCAL_PATH=./secure-data-manager-package-$evoting_version/sdm

  unzip "e-voting/secure-data-manager/secure-data-manager-packaging/target/secure-data-manager-package-$evoting_version.zip" -d ./secure-data-manager-package-$evoting_version

  echo "Creating secure-data-manager files and directories. Please wait..."
  mkdir -p secure-data-manager-$evoting_version
  cp -r e-voting/secure-data-manager/secure-data-manager-frontend secure-data-manager-$evoting_version/
  npm ci --prefix secure-data-manager-$evoting_version/secure-data-manager-frontend

  mkdir -p $SDM_LOCAL_PATH/sdmConfig
  mkdir -p C:/tmp/sdm-output


  cp evoting-e2e-dev/docker-compose/testdata/secure-data-manager-setup/sdmConfig/database_password.properties $SDM_LOCAL_PATH/sdmConfig/database_password.properties

  echo "Configuring global secure-data-manager instances properties. Please wait..."
  printf "\nrole.isSetup=false" >>$SDM_LOCAL_PATH/../application.properties
  printf "\nrole.isTally=false" >>$SDM_LOCAL_PATH/../application.properties
  printf "\nimport.export.zip.password=LongPassword_ImportExport1" >>$SDM_LOCAL_PATH/../application.properties
  printf "\nchoiceCodeGenerationChunkSize=3" >>$SDM_LOCAL_PATH/../application.properties

  echo "Creating setup, online and tally secure-data-manager. Please wait..."
  cp -R ./secure-data-manager-package-$evoting_version ./secure-data-manager-$evoting_version/SetupSDM
  cp -R ./secure-data-manager-package-$evoting_version ./secure-data-manager-$evoting_version/TallySDM
  mv ./secure-data-manager-package-$evoting_version ./secure-data-manager-$evoting_version/OnlineSDM

  cp evoting-e2e-dev/scripts/start-sdm-online.bat secure-data-manager-$evoting_version/OnlineSDM/
  cp evoting-e2e-dev/scripts/start-sdm-setup.bat secure-data-manager-$evoting_version/SetupSDM/
  cp evoting-e2e-dev/scripts/start-sdm-tally.bat secure-data-manager-$evoting_version/TallySDM/

  echo "Configuring specific secure-data-manager instances properties. Please wait..."
  sed -i 's/role.isSetup=false/role.isSetup=true/g' ./secure-data-manager-$evoting_version/SetupSDM/application.properties
  sed -i 's/role.isTally=false/role.isTally=true/g' ./secure-data-manager-$evoting_version/TallySDM/application.properties

  printf "\nverifier.export.zip.password=LongPassword_VerifierExport1" >>./secure-data-manager-$evoting_version/SetupSDM/application.properties
  printf "\nverifier.export.zip.password=LongPassword_VerifierExport1" >>./secure-data-manager-$evoting_version/TallySDM/application.properties

  printf "\nvoter.portal.enabled=false" >>./secure-data-manager-$evoting_version/SetupSDM/application.properties
  printf "\nvoter.portal.enabled=false" >>./secure-data-manager-$evoting_version/TallySDM/application.properties

  printf "\nsdm.output.folder.path=C://tmp//sdm-output" >>./secure-data-manager-$evoting_version/SetupSDM/application.properties
  printf "\nsdm.output.folder.path=C://tmp//sdm-output" >>./secure-data-manager-$evoting_version/TallySDM/application.properties
  printf "\nsdm.output.folder.path=C://tmp//sdm-output" >>./secure-data-manager-$evoting_version/OnlineSDM/application.properties

  echo "Adding configuration files to setup secure-data-manager. Please wait..."
  mkdir ./secure-data-manager-$evoting_version/SetupSDM/sdm/input
  cp -R evoting-e2e-dev/docker-compose/testdata/tools/DIS/Post_E2E_DEV/output/batch/configuration-anonymized.xml ./secure-data-manager-$evoting_version/SetupSDM/sdm/input/configuration-anonymized.xml

  echo "Adding keystores to setup and tally instances. Please wait..."
  cp -R evoting-e2e-dev/docker-compose/testdata/secure-data-manager-setup/direct-trust/. ./secure-data-manager-$evoting_version/SetupSDM/sdm/direct-trust
  cp -R evoting-e2e-dev/docker-compose/testdata/secure-data-manager-tally/direct-trust/. ./secure-data-manager-$evoting_version/TallySDM/sdm/direct-trust

  echo "Setup completed! You can now run the SetupSDM 'SecureDataManager.exe' application!"

  cd evoting-e2e-dev
}

##########################
########## Main ##########
##########################

reset_testdata
define_compose_file_options
rebuild_service_images

echo "Starting all services"
docker compose ${composeFileOptions} stop
docker compose ${composeFileOptions} up -d --force-recreate

echo "Extracting and configuring the three secure-data-manager instances (OnlineSDM, SetupSDM, TallySDM)."
prepare_multiple_sdm

echo "End-to-end environment of e-voting ready!"

echo "Starting to listen on docker container logs..."
docker compose ${composeFileOptions} logs --follow | grep --colour "SEVERE\|ERROR\|WARN"
