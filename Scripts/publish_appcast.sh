#!/bin/bash
# Run after publishing the release and its DMG. Safe to retry with the same inputs.
set -euo pipefail
cd "$(dirname "$0")/.."

if [ "$#" -ne 3 ] || [ -z "${SPARKLE_TOOLS_DIR:-}" ]; then
    echo "Usage: SPARKLE_TOOLS_DIR=/path/to/Sparkle/bin bash Scripts/publish_appcast.sh vVERSION DMG NOTES.txt" >&2
    exit 2
fi

tag="$1"
dmg="$2"
notes="$3"
repo="w8y56f/RightMouseMenu"
remote="https://github.com/$repo.git"
feed="https://raw.githubusercontent.com/$repo/updates/appcast.xml"
asset=$(basename "$dmg")
download="https://github.com/$repo/releases/download/$tag/$asset"
case "$asset" in
    RightMouseMenu-"${tag#v}"*.dmg) ;;
    *) echo "DMG filename does not match $tag." >&2; exit 2 ;;
esac

scratch=$(mktemp -d)
mount="$scratch/mount"
mounted=false
cleanup() {
    if "$mounted"; then
        hdiutil detach "$mount" -quiet || return
    fi
    rm -rf "$scratch"
}
trap cleanup EXIT

# Verify the same unauthenticated asset URL the app will use.
flags=(--fail --silent --show-error --location --proto '=https' --proto-redir '=https')
curl "${flags[@]}" --retry 3 "$download" -o "$scratch/$asset"
digest=$(shasum -a 256 < "$dmg")
if [ "$digest" != "$(shasum -a 256 < "$scratch/$asset")" ]; then
    echo "Public asset SHA-256 differs from the local DMG." >&2
    exit 1
fi
echo "Verified public DMG SHA-256 ${digest%% *}"

mkdir "$mount"
hdiutil attach "$scratch/$asset" -readonly -nobrowse -mountpoint "$mount" -quiet
mounted=true
app="$mount/RightMouseMenu.app"
codesign --verify --deep --strict "$app"
plist="$app/Contents/Info.plist"
read_info() { /usr/libexec/PlistBuddy -c "Print :$1" "$plist"; }
[ "$(read_info CFBundleIdentifier)" = "com.stone.rightmousemenu" ]
[ "$(read_info CFBundleShortVersionString)" = "${tag#v}" ]
[ "$(read_info SUFeedURL)" = "$feed" ]
[ "$(read_info SURequireSignedFeed)" = true ]
[ "$(read_info SUVerifyUpdateBeforeExtraction)" = true ]

checkout="$scratch/updates"
git init -q -b updates "$checkout"
existing=$(git ls-remote "$remote" refs/heads/updates)
if [ -n "$existing" ]; then
    git -C "$checkout" pull -q --ff-only "$remote" refs/heads/updates
fi
python3 Scripts/make_appcast.py "$plist" "$scratch/$asset" "$download" "$notes" "$scratch/appcast.xml" --tools "$SPARKLE_TOOLS_DIR"
if [ -f "$checkout/appcast.xml" ]; then
    # On a retry keep the published bytes. A build number must never be reused for different content.
    python3 - "$checkout/appcast.xml" "$scratch/appcast.xml" <<'PY'
import sys
from pathlib import Path
from xml.etree import ElementTree as ET

ns = {'sparkle': 'http://www.andymatuschak.org/xml-namespaces/sparkle'}
old = ET.parse(sys.argv[1]).find('./channel/item')
new = ET.parse(sys.argv[2]).find('./channel/item')
build = lambda item: int(item.findtext('sparkle:version', namespaces=ns))
if build(new) < build(old):
    sys.exit('The new build number must increase.')
if build(new) == build(old):
    old.remove(old.find('pubDate'))
    new.remove(new.find('pubDate'))
    if ET.tostring(new) != ET.tostring(old):
        sys.exit('This build number is already published with different content.')
    Path(sys.argv[2]).write_bytes(Path(sys.argv[1]).read_bytes())
PY
fi
cp "$scratch/appcast.xml" "$checkout/appcast.xml"
git -C "$checkout" add appcast.xml
if ! git -C "$checkout" diff --cached --quiet; then
    git -C "$checkout" commit -qm "Publish RightMouseMenu $tag appcast"
    git -C "$checkout" push "$remote" HEAD:refs/heads/updates
fi

# Poll the exact URL embedded in the production app without a cache-busting query.
for attempt in {1..30}; do
    if curl "${flags[@]}" --max-time 15 "$feed" -o "$scratch/public.xml" &&
        cmp -s "$checkout/appcast.xml" "$scratch/public.xml"; then
        "$SPARKLE_TOOLS_DIR/sign_update" --account rightmousemenu-release --verify "$scratch/public.xml"
        echo "Verified public signed appcast at $feed"
        exit 0
    fi
    sleep 10
done
echo "The public feed is still stale or unavailable. Retry this command with the same DMG and notes." >&2
exit 1
