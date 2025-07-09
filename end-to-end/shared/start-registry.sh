#!/usr/bin/env bash
#
# (c) Copyright 2025 Swiss Post Ltd.
#

echo "Making sure registry is up"
if [ "$(docker ps -a --filter status=running --filter name=registry -q | wc -l)" -eq 1 ]; then
  echo "Registry is running, doing nothing"
elif [ "$(docker ps -a --filter status=created --filter status=exited --filter name=registry -q | wc -l)" -eq 1 ]; then
  echo "Registry is created but not running, starting"
  docker start registry
else
  echo "Registry not created, creating and starting"
  docker rm registry #Deleting in case it exists
  docker run -d -p 5222:5000 --name registry registry:2
fi
