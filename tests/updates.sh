#!/usr/bin/env bash
set -euo pipefail
script="$PWD/modules/update.sh"
export STATE_DIRECTORY
STATE_DIRECTORY=$(mktemp -d)
cd "$STATE_DIRECTORY"
echo original > flake.lock
echo signed > allowed_signers

# Fake the network and activation boundary, and execute the actual JSON gates.
git() {
  case " $* " in
    *" rev-parse "*) echo abc ;;
    *" verify-commit "*) [[ $SIGNED == yes ]] ;;
  esac
}
curl() {
  printf '{"workflow_runs":[{"head_sha":"%s","event":"push","head_branch":"main","status":"completed","conclusion":"%s"}]}' "$HEAD_SHA" "$RESULT"
}
nix() {
  printf '{"root":"root","nodes":{"root":{"inputs":{"server":"server"}},"server":{"locked":{"rev":"%s"}}}}' "$CANDIDATE" > "$5"
}
nixos-rebuild() {
  [[ $1 == switch ]] || exit 1
  echo attempt >> attempts
  [[ $ACTIVATE == yes ]]
}
export -f git curl nix nixos-rebuild
export SIGNED=yes RESULT=success HEAD_SHA=abc CANDIDATE=abc ACTIVATE=yes

if SIGNED=no bash "$script"; then exit 1; fi
RESULT=failure bash "$script"
HEAD_SHA=other bash "$script"
if CANDIDATE=other bash "$script"; then exit 1; fi
[[ ! -f attempts && $(<flake.lock) == original ]]
if ACTIVATE=no bash "$script"; then exit 1; fi
[[ ! -f applied && $(<flake.lock) == original ]]
bash "$script"
bash "$script"
[[ $(<applied) == abc && $(wc -l < attempts) -eq 2 ]]
