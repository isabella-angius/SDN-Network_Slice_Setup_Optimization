#!/bin/bash
# Builds the Docker image used by the Containernet hosts (h1/h2) in the scenarios.
# The scenarios expect an image named "dev_test_py3", built from Dockerfile.host
# on top of the comnetsemu base image "dev_test".

set -e
cd "$(dirname "$0")"

IMAGE_NAME="dev_test_py3"
BASE_IMAGE="dev_test"

# Use plain docker if the current user can talk to the daemon, otherwise sudo.
if docker info >/dev/null 2>&1; then
    DOCKER="docker"
else
    DOCKER="sudo docker"
fi

if ! $DOCKER image inspect "$BASE_IMAGE" >/dev/null 2>&1; then
    echo "ERROR: base image '$BASE_IMAGE' not found." >&2
    echo "It is the comnetsemu base image: build it first from the comnetsemu" >&2
    echo "repository (test_containers folder), then run this script again." >&2
    exit 1
fi

echo "Building Docker image '$IMAGE_NAME' from Dockerfile.host ..."
$DOCKER build -t "$IMAGE_NAME" --file ./Dockerfile.host .
echo "Done: image '$IMAGE_NAME' is ready."
