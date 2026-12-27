#!/usr/bin/env bash
set -euo pipefail
test "$(gh api "repos/$GITHUB_REPOSITORY/commits/main" --jq .sha)" = "$GITHUB_SHA"
sudo apt-get update -qq
sudo apt-get install -y skopeo
export DOCKER_CONFIG="$RUNNER_TEMP/registry"
mkdir -m 700 "$DOCKER_CONFIG"
trap 'rm -rf "$DOCKER_CONFIG"' EXIT
printf '%s' "$GH_TOKEN" | docker login ghcr.io -u "$GITHUB_ACTOR" --password-stdin
unset GH_TOKEN
ref="$IMAGE:${TAG#v}"
declare -A digests
for arch in amd64 arm64; do
  file="oci-archive:$RUNNER_TEMP/image-$arch/image.tar"
  skopeo inspect --config "$file" | jq -e --arg a "$arch" '.architecture==$a and .os=="linux"'
  digest=$(skopeo inspect --raw "$file" | skopeo manifest-digest /dev/stdin)
  [[ "$digest" =~ ^sha256:[a-f0-9]{64}$ ]]
  digests[$arch]=$digest
done
if ! docker buildx imagetools inspect "$ref" >/dev/null 2>"$RUNNER_TEMP/error"; then
  grep -Eqi 'not found|manifest unknown' "$RUNNER_TEMP/error"
  for arch in amd64 arm64; do
    skopeo copy --authfile "$DOCKER_CONFIG/config.json" --preserve-digests \
      "oci-archive:$RUNNER_TEMP/image-$arch/image.tar" "docker://$IMAGE@${digests[$arch]}"
  done
  docker buildx imagetools create -t "$ref" "$IMAGE@${digests[amd64]}" "$IMAGE@${digests[arm64]}"
fi
digest=$(docker buildx imagetools inspect "$ref" --format '{{json .Manifest}}' |
  jq -er --arg x "${digests[amd64]}" --arg y "${digests[arm64]}" '
    select(([.manifests[] | [.platform.os,.platform.architecture,.digest]] | sort)
      == [["linux","amd64",$x],["linux","arm64",$y]]) | .digest')
[[ "$digest" =~ ^sha256:[a-f0-9]{64}$ ]]
echo "digest=$digest" >> "$GITHUB_OUTPUT"
