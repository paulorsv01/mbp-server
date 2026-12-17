set -euo pipefail

repo=paulorsv01/mpb-server
remote="https://github.com/$repo.git"
gitdir="$STATE_DIRECTORY/repo.git"
export GIT_TERMINAL_PROMPT=0

if [[ ! -d "$gitdir" ]]; then git init -q --bare "$gitdir"; fi
source_git() {
  git --git-dir="$gitdir" -c gpg.ssh.allowedSignersFile="$PWD/allowed_signers" "$@"
}
source_git fetch -q --depth=1 "$remote" refs/heads/main
rev=$(source_git rev-parse FETCH_HEAD)
if [[ -f "$STATE_DIRECTORY/applied" && $(<"$STATE_DIRECTORY/applied") == "$rev" ]]; then
  exit 0
fi

# Only a locally trusted SSH signature can authorize a system rebuild.
source_git verify-commit "$rev"
runs=$(curl --fail --silent --show-error --max-time 30 \
  "https://api.github.com/repos/$repo/actions/workflows/check.yml/runs?event=push&branch=main&head_sha=$rev&per_page=1")
if ! jq -e --arg rev "$rev" '.workflow_runs[0] |
    .head_sha == $rev and .event == "push" and .head_branch == "main" and
    .status == "completed" and .conclusion == "success"' <<< "$runs" >/dev/null; then
  echo "Waiting for checks on $rev"
  exit 0
fi

next="$STATE_DIRECTORY/candidate.lock"
nix flake update server --output-lock-file "$next"
# Reject a change to main between the Git fetch and Nix resolution.
jq -e --arg rev "$rev" '.nodes[.nodes[.root].inputs.server].locked.rev == $rev' "$next" >/dev/null
cp flake.lock "$STATE_DIRECTORY/previous.lock"
install -m 0644 "$next" flake.lock
if ! nixos-rebuild switch --flake path:/etc/nixos#mpb-server --no-update-lock-file; then
  cp "$STATE_DIRECTORY/previous.lock" flake.lock
  exit 1
fi
printf '%s\n' "$rev" > "$STATE_DIRECTORY/applied"
