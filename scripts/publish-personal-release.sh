#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 || $# -gt 2 ]]; then
  echo "Usage: $0 <version> [release-notes-file]" >&2
  exit 2
fi

VERSION="$1"
NOTES_FILE="${2:-}"
REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
METADATA="$REPO_ROOT/Tokei/Sources/Tokei/AppMetadata.swift"
cd "$REPO_ROOT"

read_metadata() {
  local key="$1"
  sed -nE "s/.*${key} = \"([^\"]+)\".*/\\1/p" "$METADATA" | head -n 1
}

APP_NAME="$(read_metadata displayName)"
ASSET_BASENAME="$(read_metadata releaseAssetBaseName)"
GITHUB_REPO="$(read_metadata githubRepositorySlug)"
GITEE_REPO="$(read_metadata giteeRepositorySlug)"
BRANCH="$(read_metadata developmentBranch)"
UPSTREAM_VERSION="$(read_metadata syncedUpstreamVersion)"
UPSTREAM_COMMIT="$(read_metadata syncedUpstreamCommit)"
CURRENT_VERSION="$(read_metadata version)"

[[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
  echo "Personal releases use an independent numeric version without a v prefix." >&2
  exit 2
}
[[ "$VERSION" == "$CURRENT_VERSION" ]] || {
  echo "Version $VERSION does not match AppMetadata.version ($CURRENT_VERSION)." >&2
  exit 2
}
[[ "$(git branch --show-current)" == "$BRANCH" ]] || {
  echo "Switch to $BRANCH before publishing." >&2
  exit 1
}
git diff --quiet && git diff --cached --quiet || {
  echo "Commit all changes before publishing." >&2
  exit 1
}
for command in gh curl python3 shasum; do
  command -v "$command" >/dev/null 2>&1 || {
    echo "Missing required command: $command" >&2
    exit 1
  }
done

GITEE_TOKEN_FILE="${GITEE_TOKEN_FILE:-}"
if [[ -z "$GITEE_TOKEN_FILE" ]]; then
  for candidate in "$HOME/.config/tokei/gitee_token" "$HOME/.config/status-trio/gitee_token"; do
    if [[ -f "$candidate" ]]; then
      GITEE_TOKEN_FILE="$candidate"
      break
    fi
  done
fi
[[ -n "$GITEE_TOKEN_FILE" && -f "$GITEE_TOKEN_FILE" ]] || {
  echo "Gitee token not found. Set GITEE_TOKEN_FILE before publishing." >&2
  exit 1
}

TMP_DIR="$(mktemp -d)"
cleanup() { rm -rf "$TMP_DIR"; }
trap cleanup EXIT

ASSET_NAME="${ASSET_BASENAME}-${VERSION}.dmg"
ASSET_PATH="$TMP_DIR/$ASSET_NAME"
CHECKSUM_NAME="$ASSET_NAME.sha256"
CHECKSUM_PATH="$TMP_DIR/$CHECKSUM_NAME"
NOTES_PATH="$TMP_DIR/release-notes.md"

echo "==> Building $APP_NAME $VERSION"
(
  cd Tokei
  TOKEI_LOCAL_BUILD=0 TOKEI_CODESIGN_IDENTITY="${TOKEI_CODESIGN_IDENTITY:--}" \
    bash package.sh
)
cp "Tokei/${ASSET_BASENAME}.dmg" "$ASSET_PATH"
(
  cd "$TMP_DIR"
  shasum -a 256 "$ASSET_NAME" > "$CHECKSUM_NAME"
)
test -s "$ASSET_PATH"
test -s "$CHECKSUM_PATH"

cat > "$NOTES_PATH" <<EOF
## 项目来源

${APP_NAME} 是基于 [cclank/tokei](https://github.com/cclank/tokei) 开发的个人二开版本。

## 上游版本同步记录

| 个人版本 | 已同步原作者版本 | 上游提交 | 说明 |
| --- | --- | --- | --- |
| ${VERSION} | ${UPSTREAM_VERSION} | ${UPSTREAM_COMMIT:0:12} | 个人功能改造与体验优化 |

## 本次更新

EOF
if [[ -n "$NOTES_FILE" ]]; then
  [[ -f "$NOTES_FILE" ]] || { echo "Release notes not found: $NOTES_FILE" >&2; exit 1; }
  cat "$NOTES_FILE" >> "$NOTES_PATH"
else
  echo "详见本次提交记录。" >> "$NOTES_PATH"
fi
cat >> "$NOTES_PATH" <<EOF

## 下载内容

- \`${ASSET_NAME}\`：macOS 通用安装包
- \`${CHECKSUM_NAME}\`：DMG 的 SHA256 校验文件

## 安装指南

打开 DMG，将 \`${APP_NAME}.app\` 拖入「应用程序」。本版本保留原 bundle id、可执行文件与数据目录，可覆盖既有 Tokei 安装。
EOF

if git show-ref --verify --quiet "refs/tags/$VERSION"; then
  [[ "$(git rev-list -n 1 "$VERSION")" == "$(git rev-parse HEAD)" ]] || {
    echo "Tag $VERSION already points at another commit." >&2
    exit 1
  }
else
  git tag "$VERSION"
fi

echo "==> Pushing $BRANCH and $VERSION to GitHub"
git push origin "$BRANCH"
git push origin "refs/tags/$VERSION"

echo "==> Publishing GitHub Release $VERSION"
if gh release view "$VERSION" -R "$GITHUB_REPO" >/dev/null 2>&1; then
  gh release upload "$VERSION" "$ASSET_PATH" "$CHECKSUM_PATH" --clobber -R "$GITHUB_REPO"
else
  gh release create "$VERSION" "$ASSET_PATH" "$CHECKSUM_PATH" \
    -R "$GITHUB_REPO" \
    --target "$BRANCH" \
    --title "$APP_NAME $VERSION" \
    --notes-file "$NOTES_PATH"
fi

GITEE_USERNAME="${GITEE_USERNAME:-${GITEE_REPO%%/*}}"
ASKPASS="$TMP_DIR/gitee-askpass.sh"
cat > "$ASKPASS" <<EOF
#!/bin/sh
case "\$1" in
  *Username*) printf '%s\n' '${GITEE_USERNAME}' ;;
  *Password*) cat '${GITEE_TOKEN_FILE}' ;;
esac
EOF
chmod 700 "$ASKPASS"

echo "==> Pushing $BRANCH and $VERSION to Gitee"
GIT_TERMINAL_PROMPT=0 GIT_ASKPASS="$ASKPASS" git push gitee "$BRANCH"
GIT_TERMINAL_PROMPT=0 GIT_ASKPASS="$ASKPASS" git push gitee "refs/tags/$VERSION"

echo "==> Publishing Gitee Release $VERSION"
GITEE_TOKEN="$(cat "$GITEE_TOKEN_FILE")"
RELEASE_ID="$(python3 - "$GITEE_REPO" "$VERSION" "$BRANCH" "$NOTES_PATH" "$GITEE_TOKEN" <<'PY'
import json
import pathlib
import sys
import urllib.error
import urllib.parse
import urllib.request

repo, tag, branch, notes_path, token = sys.argv[1:6]
base = f"https://gitee.com/api/v5/repos/{repo}/releases"

def request_json(url, method="GET", payload=None):
    data = json.dumps(payload).encode() if payload is not None else None
    headers = {"Content-Type": "application/json"} if data is not None else {}
    request = urllib.request.Request(url, data=data, headers=headers, method=method)
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)

encoded_tag = urllib.parse.quote(tag, safe="")
query = urllib.parse.urlencode({"access_token": token})
release = None
try:
    release = request_json(f"{base}/tags/{encoded_tag}?{query}")
except urllib.error.HTTPError as error:
    if error.code != 404:
        raise
if not isinstance(release, dict) or release.get("id") is None:
    release = request_json(base, method="POST", payload={
        "access_token": token,
        "tag_name": tag,
        "name": tag,
        "body": pathlib.Path(notes_path).read_text(encoding="utf-8"),
        "prerelease": False,
        "target_commitish": branch,
    })
print(release["id"])
PY
)"

for artifact in "$ASSET_PATH" "$CHECKSUM_PATH"; do
  curl -fsS -X POST "https://gitee.com/api/v5/repos/${GITEE_REPO}/releases/${RELEASE_ID}/attach_files" \
    -F "access_token=${GITEE_TOKEN}" \
    -F "file=@${artifact}" >/dev/null
done

echo "==> Verifying release assets"
gh release view "$VERSION" -R "$GITHUB_REPO" --json tagName,url,assets
curl -fsS "https://gitee.com/api/v5/repos/${GITEE_REPO}/releases/tags/${VERSION}" \
  | python3 -c 'import json, sys; release=json.load(sys.stdin); print(json.dumps({"tag_name": release.get("tag_name"), "assets": [asset.get("name") for asset in release.get("assets", [])]}, ensure_ascii=False))'

echo "==> $APP_NAME $VERSION published to GitHub and Gitee"
