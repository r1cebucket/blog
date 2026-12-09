#!/usr/bin/env bash
# Deploy the newest GitHub Release of the blog into a web root.
# Safe to run from cron: exits quietly when the published checksum matches
# the one already deployed.

set -euo pipefail

REPO="${REPO:-r1cebucket/blog}"
ASSET="${ASSET:-blog-static.tar.gz}"
WEBROOT="${WEBROOT:-/srv/blog}"
STATE_DIR="${STATE_DIR:-/var/lib/blog-deploy}"
BASE="${BASE:-https://github.com/${REPO}/releases/latest/download}"

STATE_FILE="${STATE_DIR}/current.sha256"
LOCK_FILE="${STATE_DIR}/lock"

log() { printf '%s %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$*"; }
die() { log "ERROR: $*"; exit 1; }

mkdir -p "$STATE_DIR"

exec 9>"$LOCK_FILE"
flock -n 9 || { log "another run is active, skipping"; exit 0; }

current=""
if [ -f "$STATE_FILE" ]; then
  current="$(tr -d '[:space:]' < "$STATE_FILE")"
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
  log "up to date (${remote_sha:0:12})"
  exit 0
fi

log "update ${current:0:12} -> ${remote_sha:0:12}"

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

curl -fsSL --retry 3 --connect-timeout 10 --max-time 300 \
  -o "$tmp/$ASSET" "${BASE}/${ASSET}" || die "download failed"

printf '%s  %s\n' "$remote_sha" "$tmp/$ASSET" | sha256sum -c --quiet - \
  || die "checksum mismatch, live site untouched"

mkdir -p "$tmp/site"
tar -xzf "$tmp/$ASSET" -C "$tmp/site" || die "cannot extract $ASSET"
[ -f "$tmp/site/index.html" ] || die "archive contains no index.html"

mkdir -p "$WEBROOT"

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

printf '%s\n' "$remote_sha" > "$STATE_FILE"
log "deployed ${remote_sha:0:12} to ${WEBROOT}"
