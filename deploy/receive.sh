#!/usr/bin/env bash
# On the server: /opt/tuneiq/receive.sh, installed by hand. Reads the output of pack.sh on standard input, builds the
# image, switches over, and goes back to the previous version if the new one is unhealthy.
# GitHub's key is limited to this one command in authorized_keys. The compose file here is never taken from the
# upload, so what arrives cannot change ports, mounts or privileges.
set -euo pipefail
cd /opt/tuneiq
TAG=${1:-${SSH_ORIGINAL_COMMAND:-}}
[[ $TAG =~ ^[0-9a-f]{7,40}$ ]] || { echo "Expected a commit id"; exit 1; }
exec 9> .lock
flock -w 600 9 || { echo "Another deployment is still running"; exit 1; }

IN=$(mktemp -d)
trap 'rm -rf "$IN"' EXIT
head -c 150000000 > "$IN/in.tar.gz"
gzip -t "$IN/in.tar.gz" || { echo "The upload was cut off, nothing changed"; exit 1; }
mkdir "$IN/build"
tar -xzf "$IN/in.tar.gz" -C "$IN/build" --no-same-owner --no-same-permissions Dockerfile app.jar
# Lowest priority: other sites live on this machine
nice -n 19 docker build -q -t "tuneiq-backend:$TAG" "$IN/build"

OLD=$(sed -n 's/^TAG=//p' .env)
use() { sed -i '/^TAG=/d' .env; echo "TAG=$1" >> .env; }
use "$TAG"
if docker compose up -d --no-build --wait --wait-timeout 120; then
  echo "Live: $TAG"
  # Keep this version and the previous one
  docker images tuneiq-backend --format '{{.Tag}}' | grep -vxE "$TAG|${OLD:-none}" | xargs -r -I{} docker rmi "tuneiq-backend:{}" > /dev/null || true
else
  docker compose logs --tail 30
  if [ -n "$OLD" ]; then use "$OLD"; docker compose up -d --no-build; echo "Went back to $OLD"; fi
  exit 1
fi
