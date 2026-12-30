#!/usr/bin/env bash
# Writes what the server needs to standard output: the packaged backend and its Dockerfile. Run after `./mvnw package`.
set -euo pipefail
cd "$(dirname "$0")/../backend"
OUT=$(mktemp -d)
trap 'rm -rf "$OUT"' EXIT
cp Dockerfile target/tuneiq-backend-*.jar "$OUT"
mv "$OUT"/tuneiq-backend-*.jar "$OUT/app.jar"
tar -czf - -C "$OUT" Dockerfile app.jar
