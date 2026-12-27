#!/usr/bin/env bash
set -euo pipefail
test "$(gh api "repos/$GITHUB_REPOSITORY/commits/main" --jq .sha)" = "$GITHUB_SHA"
test "$(sha256sum "$RUNNER_TEMP/notes.md" | cut -d' ' -f1)" = "$NOTES_HASH"
ref="$IMAGE:${TAG#v}"
test "$(docker buildx imagetools inspect "$ref" --format '{{.Manifest.Digest}}')" = "$DIGEST"
notes="$RUNNER_TEMP/public.md"
{
  cat "$RUNNER_TEMP/notes.md"
  printf '\n## Docker 镜像\n\n- 版本：`%s`\n- 固定摘要：`%s@%s`\n- 架构：`linux/amd64`、`linux/arm64`\n' "$ref" "$IMAGE" "$DIGEST"
  printf '\n[部署、升级与备份指南](https://github.com/%s/blob/main/DEPLOY.md)\n' "$GITHUB_REPOSITORY"
} > "$notes"
existing=$(gh api "repos/$GITHUB_REPOSITORY/git/matching-refs/tags/$TAG" |
  jq -r --arg r "refs/tags/$TAG" '.[]|select(.ref==$r)|.object.sha')
if [[ -z "$existing" ]]; then
  gh api "repos/$GITHUB_REPOSITORY/git/refs" -f ref="refs/tags/$TAG" -f sha="$GITHUB_SHA" >/dev/null
fi
test "$(gh api "repos/$GITHUB_REPOSITORY/commits/$TAG" --jq .sha)" = "$GITHUB_SHA"
if body=$(gh release view "$TAG" --json body --jq .body 2>/dev/null); then
  test "$body" = "$(<"$notes")"
  exit 0
fi
flags=()
if [[ "$TAG" == *-* ]]; then flags+=(--prerelease); fi
gh release create "$TAG" --verify-tag --title "NewEraTV $TAG" --notes-file "$notes" "${flags[@]}"
