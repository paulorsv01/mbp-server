#!/usr/bin/env bash
set -euo pipefail
docker() {
  printf '%s\n' "$*"
  [[ -z ${DOCKER_CONTEXT:-} ]]
}
export -f docker
export DOCKER_CONTEXT=other
export CI_DOCKER_SOCKET=/run/user/1101/docker.sock
result=$(bash modules/ci-cleanup.sh)
[[ $result == "--host unix://$CI_DOCKER_SOCKET volume prune --force" ]]
if CI_DOCKER_SOCKET=/var/run/docker.sock bash modules/ci-cleanup.sh; then
  echo 'The hook accepted the global socket.' >&2
  exit 1
fi
