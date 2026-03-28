#!/usr/bin/env bash
# Configure local Git identity + GitHub SSH remotes for crypto work (TheGiver44).
# Expects ~/.ssh/config Host alias (default: github-thegiver44) → github.com with
# IdentityFile for TheGiver44.
#
# Usage:
#   ./scripts/setup-crypto-git-thegiver44.sh              # current directory repo
#   ./scripts/setup-crypto-git-thegiver44.sh /path/to/repo
#   ./scripts/setup-crypto-git-thegiver44.sh --traverse ~/2025-Apps/FUN/crypto
#
# Optional env overrides:
#   THEGIVER_NAME  (default: TheGiver44)
#   THEGIVER_EMAIL (default: dgoatcrypto@gmail.com)
#   GITHUB_SSH_HOST (default: github-thegiver44)

set -euo pipefail

THEGIVER_NAME="${THEGIVER_NAME:-TheGiver44}"
THEGIVER_EMAIL="${THEGIVER_EMAIL:-dgoatcrypto@gmail.com}"
GITHUB_SSH_HOST="${GITHUB_SSH_HOST:-github-thegiver44}"

usage() {
  cat <<'EOF'
Usage: setup-crypto-git-thegiver44.sh [DIR]
       setup-crypto-git-thegiver44.sh --traverse ROOT_DIR

Without --traverse: sets user.name / user.email in DIR (default: cwd) and rewrites
git@github.com:* remote URLs to git@<GITHUB_SSH_HOST>:*.

With --traverse: does the same for every Git repo under ROOT_DIR (finds .../.git).

Env: THEGIVER_NAME, THEGIVER_EMAIL, GITHUB_SSH_HOST
EOF
}

configure_one() {
  local repo="$1"
  if [[ ! -d "$repo/.git" ]]; then
    printf 'skip (not a git repo): %s\n' "$repo"
    return 0
  fi

  git -C "$repo" config user.name "$THEGIVER_NAME"
  git -C "$repo" config user.email "$THEGIVER_EMAIL"
  printf 'identity: %s <%s>  →  %s\n' "$THEGIVER_NAME" "$THEGIVER_EMAIL" "$repo"

  local remote url suffix newurl
  while IFS= read -r remote; do
    [[ -z "$remote" ]] && continue
    url="$(git -C "$repo" remote get-url "$remote" 2>/dev/null || true)"
    [[ -z "$url" ]] && continue
    case "$url" in
      git@github.com:*)
        suffix="${url#git@github.com:}"
        newurl="git@${GITHUB_SSH_HOST}:${suffix}"
        git -C "$repo" remote set-url "$remote" "$newurl"
        printf '  remote %s: %s → %s\n' "$remote" "$url" "$newurl"
        ;;
      git@"${GITHUB_SSH_HOST}":*)
        printf '  remote %s: already using %s (unchanged)\n' "$remote" "$GITHUB_SSH_HOST"
        ;;
      *)
        printf '  remote %s: %s (not git@github.com; left as-is)\n' "$remote" "$url"
        ;;
    esac
  done < <(git -C "$repo" remote)
}

TRAVERS_ROOT=""
REPO_ARG=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --traverse)
      if [[ $# -lt 2 ]]; then
        printf '%s\n' "error: --traverse requires a directory" >&2
        exit 1
      fi
      TRAVERS_ROOT="$2"
      shift 2
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    -*)
      printf 'unknown option: %s\n' "$1" >&2
      usage >&2
      exit 1
      ;;
    *)
      if [[ -n "$REPO_ARG" ]]; then
        printf '%s\n' "error: only one REPO path allowed (use --traverse for many repos)" >&2
        exit 1
      fi
      REPO_ARG="$1"
      shift
      ;;
  esac
done

if [[ -n "$TRAVERS_ROOT" ]]; then
  if [[ ! -d "$TRAVERS_ROOT" ]]; then
    printf '%s\n' "error: not a directory: $TRAVERS_ROOT" >&2
    exit 1
  fi
  # Resolve to absolute path for clearer output
  TRAVERS_ROOT="$(cd "$TRAVERS_ROOT" && pwd)"
  printf 'traversing: %s\n' "$TRAVERS_ROOT"
  while IFS= read -r gitdir; do
    [[ -z "$gitdir" ]] && continue
    configure_one "$(dirname "$gitdir")"
  done < <(find "$TRAVERS_ROOT" -type d -name .git 2>/dev/null | LC_ALL=C sort)
elif [[ -n "$REPO_ARG" ]]; then
  configure_one "$(cd "$REPO_ARG" && pwd)"
else
  configure_one "$(pwd)"
fi

printf 'done.\n'
