#!/usr/bin/env bash
set -euo pipefail
exec 3>&1 >/dev/null 2>&1
dir=$(dirname "$0")
root=$RUNNER_TEMP
trap 'rm -rf "$RUNNER_TEMP/input"' EXIT
echo "COMPILE_01" >&3
docker buildx build --no-cache --provenance=false --sbom=false \
  -f "$dir/Build.Dockerfile" --output "type=local,dest=$root/bin" "$root/input"
echo "COMPILE_02" >&3
bash "$dir/check.sh" "$root/bin"
