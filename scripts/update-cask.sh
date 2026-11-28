#!/usr/bin/env bash
# 发版后运行：下载 GitHub Release 上实际发布的 Universal Zip，把它的版本号与 SHA256 写进 Casks/msnip.rb。
#
# 哈希必须取自用户实际会下载的那个文件：Release 里的 Universal 包由 CI 构建，
# 本机重新打包得到的 Zip 字节不同，用本机哈希会让所有 brew 用户安装失败。
#
# 用法：bash scripts/update-cask.sh [版本号] [--zip <文件>] [--notarized]
#   版本号        省略时读取 scripts/bundle.sh 中的 VERSION
#   --zip <文件>  不下载，直接对这个文件算哈希；只能传与上传到 Release 的完全相同的文件（发版 workflow 用）
#   --notarized   发布包已经过 Apple 公证：顺带删掉 Cask 里清除隔离属性的 postflight
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
CASK="$ROOT_DIR/Casks/msnip.rb"

VERSION=""
LOCAL_ZIP=""
NOTARIZED=0
while [ $# -gt 0 ]; do
    case "$1" in
        --zip)
            [ $# -ge 2 ] || { echo "❌ --zip 需要文件路径" >&2; exit 1; }
            LOCAL_ZIP="$2"
            shift 2
            ;;
        --notarized) NOTARIZED=1; shift ;;
        -*) echo "❌ 未知参数: $1" >&2; exit 1 ;;
        *) VERSION="$1"; shift ;;
    esac
done
VERSION="${VERSION:-$(sed -n 's/^VERSION="\(.*\)"$/\1/p' "$ROOT_DIR/scripts/bundle.sh" | head -n 1)}"
if [[ ! "$VERSION" =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
    echo "❌ 无效版本号: '$VERSION'" >&2
    exit 1
fi

URL_TEMPLATE="$(sed -n 's/^  url "\(.*\)"$/\1/p' "$CASK" | head -n 1)"
if [ -z "$URL_TEMPLATE" ]; then
    echo "❌ 未能从 $CASK 读取 url 行" >&2
    exit 1
fi
URL="${URL_TEMPLATE//\#\{version\}/$VERSION}"

TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT
ZIP="$TMP_DIR/release.zip"

if [ -n "$LOCAL_ZIP" ]; then
    [ -f "$LOCAL_ZIP" ] || { echo "❌ 找不到 Zip: $LOCAL_ZIP" >&2; exit 1; }
    [ "$(basename "$LOCAL_ZIP")" = "$(basename "$URL")" ] || {
        echo "❌ Zip 文件名 $(basename "$LOCAL_ZIP") 与 Cask 下载地址的文件名 $(basename "$URL") 不一致" >&2
        exit 1
    }
    echo "==> 使用本地发布包: $(basename "$LOCAL_ZIP")"
    cp "$LOCAL_ZIP" "$ZIP"
else
    echo "==> 下载线上发布包: $URL"
    curl -fsSL --retry 3 --proto '=https' -o "$ZIP" "$URL"
fi

ZIP_VERSION="$(unzip -p "$ZIP" "MSnip.app/Contents/Info.plist" 2>/dev/null \
    | plutil -extract CFBundleShortVersionString raw -o - - 2>/dev/null || true)"
if [ "$ZIP_VERSION" != "$VERSION" ]; then
    echo "❌ 包内 App 版本 '${ZIP_VERSION:-无法读取}' 与目标版本 '$VERSION' 不一致，未修改 Cask" >&2
    exit 1
fi

SHA="$(shasum -a 256 "$ZIP" | awk '{print $1}')"
if [[ ! "$SHA" =~ ^[0-9a-f]{64}$ ]]; then
    echo "❌ SHA256 计算失败: '$SHA'" >&2
    exit 1
fi

sed -E \
    -e "s/^  version \".*\"$/  version \"$VERSION\"/" \
    -e "s/^  sha256 .*$/  sha256 \"$SHA\"/" \
    "$CASK" > "$TMP_DIR/msnip.rb"

if [ "$NOTARIZED" = "1" ]; then
    # 公证包能直接通过 Gatekeeper，不再需要 postflight 里的 xattr -cr；连同其后的空行一起删除
    awk '
        /^  postflight do$/ { skip = 1; next }
        skip && /^  end$/   { skip = 0; drop_blank = 1; next }
        skip                { next }
        drop_blank && /^$/  { drop_blank = 0; next }
        { drop_blank = 0; print }
    ' "$TMP_DIR/msnip.rb" > "$TMP_DIR/msnip.notarized.rb"
    mv "$TMP_DIR/msnip.notarized.rb" "$TMP_DIR/msnip.rb"
    if grep -q 'postflight\|xattr' "$TMP_DIR/msnip.rb"; then
        echo "❌ 未能删除 Cask 的 postflight，未修改" >&2
        exit 1
    fi
fi

if ! grep -qx "  version \"$VERSION\"" "$TMP_DIR/msnip.rb" || ! grep -qx "  sha256 \"$SHA\"" "$TMP_DIR/msnip.rb"; then
    echo "❌ Cask 中未找到 version / sha256 行，未修改" >&2
    exit 1
fi
cat "$TMP_DIR/msnip.rb" > "$CASK"

echo "✅ 已更新 Casks/msnip.rb"
echo "  version: $VERSION"
echo "  sha256:  $SHA"
echo "  记得提交该文件；之后若重新上传了同名 Zip，需要再运行一次本脚本。"
