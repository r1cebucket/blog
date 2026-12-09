#!/usr/bin/env bash
# Deploy the newest GitHub Release of the blog into a directory.
#
# Usage: deploy-from-release.sh [TARGET]
#   TARGET   directory to deploy into (must exist)
#            defaults to $WEBROOT, then to the current directory
#
# Safe to run from cron: exits quietly when the published checksum matches
# the one already deployed to that same directory.

set -euo pipefail

REPO="${REPO:-r1cebucket/blog}"
ASSET="${ASSET:-blog-static.tar.gz}"
STATE_DIR="${STATE_DIR:-/var/lib/blog-deploy}"
BASE="${BASE:-https://github.com/${REPO}/releases/latest/download}"

LOCK_FILE="${STATE_DIR}/lock"

log() { printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*"; }
die() { log "ERROR: $*"; exit 1; }

usage() {
  cat <<'EOF'
Usage: deploy-from-release.sh [TARGET]

  TARGET   directory to deploy into (must exist)
           defaults to $WEBROOT, then to the current directory

Environment overrides:
  REPO, ASSET, BASE, WEBROOT, STATE_DIR
EOF
}

case "${1:-}" in
  -h|--help) usage; exit 0 ;;
esac

WEBROOT="${1:-${WEBROOT:-$PWD}}"

[ -d "$WEBROOT" ] || die "target directory does not exist: $WEBROOT"
target_input="$WEBROOT"
WEBROOT="$(cd "$target_input" 2>/dev/null && pwd)" || die "cannot resolve target: $target_input"

case "$WEBROOT" in
  /|/root|/home|/usr|/etc|/bin|/sbin|/lib|/lib64|/boot|/dev|/proc|/sys|/var|/opt|/srv|/tmp)
    die "refusing to deploy into $WEBROOT - pass an explicit target such as /srv/blog" ;;
esac

target_hash="$(printf '%s' "$WEBROOT" | sha256sum | cut -c1-16)"
STATE_FILE="${STATE_DIR}/state-${target_hash}.sha256"

mkdir -p "$STATE_DIR"

exec 9>"$LOCK_FILE"
flock -n 9 || { log "another run is active, skipping"; exit 0; }

current=""
if [ -f "$STATE_FILE" ]; then
  cur_sha="$(awk -F'\t' 'NR==1 {print $1}' "$STATE_FILE")"
  cur_path="$(awk -F'\t' 'NR==1 {print $2}' "$STATE_FILE")"
  if [ "$cur_path" = "$WEBROOT" ]; then
    current="$cur_sha"
  fi
fi

remote_sha="$(
  curl -fsSL --retry 3 --connect-timeout 10 --max-time 30 \
    "${BASE}/${ASSET}.sha256" | awk 'NR==1 {print $1}'
)" || die "cannot fetch ${BASE}/${ASSET}.sha256"

case "$remote_sha" in
  *[!0-9a-f]*) die "unexpected checksum: ${remote_sha}" ;;
esac
[ "${#remote_sha}" -eq 64 ] || die "unexpected checksum length: ${remote_sha}"

if [ "$remote_sha" = "$current" ]; then
  log "up to date (${remote_sha:0:12}) in ${WEBROOT}"
  exit 0
fi

log "update ${current:0:12} -> ${remote_sha:0:12} in ${WEBROOT}"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

curl -fsSL --retry 3 --connect-timeout 10 --max-time 300 \
  -o "$tmp/$ASSET" "${BASE}/${ASSET}" || die "download failed"

printf '%s  %s\n' "$remote_sha" "$tmp/$ASSET" | sha256sum -c --quiet - \
  || die "checksum mismatch, live site untouched"

mkdir -p "$tmp/site"
tar -xzf "$tmp/$ASSET" -C "$tmp/site" || die "cannot extract $ASSET"
[ -f "$tmp/site/index.html" ] || die "archive contains no index.html"

# Remove files the new build does not contain (rsync --delete equivalent).
if [ -n "$(ls -A "$WEBROOT" 2>/dev/null)" ]; then
  (cd "$tmp/site" && find . -type f -printf '%P\n') | sort > "$tmp/new.list"
  (cd "$WEBROOT" && find . -type f -printf '%P\n') | sort > "$tmp/old.list"
  comm -13 "$tmp/new.list" "$tmp/old.list" | while IFS= read -r rel; do
    rm -f -- "$WEBROOT/$rel"
  done
fi

cp -a "$tmp/site/." "$WEBROOT/"
find "$WEBROOT" -mindepth 1 -type d -empty -delete 2>/dev/null || true

printf '%s\t%s\n' "$remote_sha" "$WEBROOT" > "$STATE_FILE"
log "deployed ${remote_sha:0:12} to ${WEBROOT}"
