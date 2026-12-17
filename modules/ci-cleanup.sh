set -euo pipefail

# Only the disposable CI daemon is allowed here, even if the caller changed context.
: "${CI_DOCKER_SOCKET:?missing CI socket}"
[[ $CI_DOCKER_SOCKET =~ ^/run/user/[0-9]+/docker\.sock$ ]] || exit 1
unset DOCKER_CONTEXT
ci_docker() {
  docker --host "unix://$CI_DOCKER_SOCKET" "$@"
}
for _ in {1..30}; do
  if ci_docker info >/dev/null 2>&1; then
    # No --all. Preserve named volumes and any volumes still attached.
    ci_docker volume prune --force
    exit 0
  fi
  sleep 1
done
echo 'CI Docker daemon unavailable' >&2
exit 1
