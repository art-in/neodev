#!/bin/bash

# Runs docker container with neovim.
#
# Usage: run.sh <project-dir>
#
# E.g.:  run.sh ~/Projects/rust-sandbox
#
# This script will run neovim in docker container, and also mount project
# directory and some other stuff from host filesystem into container.

# exit on first error
set -e

PROJECT_DIR=$(realpath $1)
PROJECT_NAME=$(basename "$PROJECT_DIR")
IMAGE_NAME=$PROJECT_NAME
CONTAINER_NAME="ndev-$PROJECT_NAME"
CONTAINER_WORK_DIR=/opt/workspace
SCRIPT_DIR=$(dirname "$(realpath "$0")")
# use absolute dir paths because docker doesn't work with relative ones
HOME_DIR=$(cd ~ && pwd)

# create a pipe, through which containers can open staff in host OS (e.g. browser links)
"$SCRIPT_DIR/browser_pipe.sh"

# per-project ports
PORTS=()
if [ "$PROJECT_NAME" = "project-a" ]; then
  # PORTS+=(-p 80:80)
  :
elif [ "$PROJECT_NAME" = "project-b" ]; then
  # PORTS+=(-p 8080:8080)
  # PORTS+=(-p 5432:5432)
  :
fi

# define the command as a strings array, to be able to add per-line comments
CMD=(
  docker run
    --name $CONTAINER_NAME
    --security-opt seccomp=unconfined # for valgrind to work inside container - disables ASLR for profiling

    --mount type=bind,source=$PROJECT_DIR,target=$CONTAINER_WORK_DIR
    --mount type=bind,source=$HOME_DIR/.config/nvim,target=/root/.config/nvim
    --mount type=bind,source=$HOME_DIR/.gitconfig,target=/root/.gitconfig # github config (user/email/etc.)
    --mount type=bind,source=/tmp/browser_pipe,target=/tmp/browser_pipe # see browser_pipe.sh

    # named volumes persist files in target directories independently of the container,
    # so they survive container removal and recreation, which happens on every "docker run"

    # share these volumes between all containers
    --mount type=volume,source=nvim-data,target=/root/.local/share/nvim # nvim plugins

    # keep these volumes project-specific where the state may depend on the environment.
    # otherwise, e.g. sharing the same rustup volume between containers would mean that
    # changing the rust toolchain in one container affects all other containers
    --mount type=volume,source=$PROJECT_NAME-uv-data,target=/root/.local/share/uv # python binaries
    --mount type=volume,source=$PROJECT_NAME-cargo-data,target=/usr/local/cargo # rust cargo cache
    --mount type=volume,source=$PROJECT_NAME-rustup-data,target=/usr/local/rustup # rust rustup toolchain

    --workdir $CONTAINER_WORK_DIR

    # remove the container on exit so repeated "docker run" commands don't leave
    # stopped containers behind in host file system
    --rm

    -it

    # allow catching TCP dump with tshark
    --cap-add=NET_RAW
    --cap-add=NET_ADMIN

    "${PORTS[@]}"

    $IMAGE_NAME

    nvim .
)

"${CMD[@]}"

