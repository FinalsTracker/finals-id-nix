#!/bin/sh
# Update sources.json from the finals.id update feed.
# Safe for a half published release: it bumps only when every file of the new version exists
# and every signature verifies. Otherwise it prints the reason, exits 0 and changes nothing.
# Needs: jq, nix (flakes enabled), curl, base64. minisign comes from nixpkgs if missing.
set -eu

FEED="https://finalstrackercdn.tyr.gg/latest.json"
# Public minisign key from the desktop app's tauri.conf.json (plugins.updater.pubkey).
PUBKEY_B64="dW50cnVzdGVkIGNvbW1lbnQ6IG1pbmlzaWduIHB1YmxpYyBrZXk6IDVCNUVEREY3NTc5OTBFRTkKUldUcERwbFg5OTFlVytRQjAvQzBhTGtjb3JYTUdhbEx0VXFhdGU2QVFHOVNlbTk4a2o2SVNqNDEK"

# The .deb and .deb.sig URLs follow from the AppImage URL (confirmed pattern):
# <version>/Finals.id%20Companion%20App_<version>_amd64.deb and _arm64.deb, each with .sig beside it.
deb_url() { # <appimage url> <deb arch>
  printf '%s' "$1" | sed -E "s/_(amd64|aarch64)\.AppImage\$/_$2.deb/"
}
deb_sig_url() { # <deb url>
  printf '%s.sig' "$1"
}

root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# The release trigger arrives right after the upload, so files may lag. The workflow sets
# UPDATE_RETRIES=10. Each retry restarts the script after UPDATE_RETRY_DELAY seconds.
# Locally the default is one try. sources.json is only written at the very end.
skip() {
  attempt=${UPDATE_ATTEMPT:-1}
  if [ "$attempt" -lt "${UPDATE_RETRIES:-1}" ]; then
    echo "attempt $attempt: $*. Retrying in ${UPDATE_RETRY_DELAY:-60} s." >&2
    sleep "${UPDATE_RETRY_DELAY:-60}"
    UPDATE_ATTEMPT=$((attempt + 1)) exec sh "$0"
  fi
  echo "::warning::no update: $*" >&2
  echo "no update: $*"
  exit 0
}

nixcmd() { nix --extra-experimental-features "nix-command flakes" "$@"; }

if command -v minisign >/dev/null 2>&1; then
  minisign_run() { minisign "$@"; }
else
  minisign_run() { nixcmd run nixpkgs#minisign -- "$@"; }
fi

http_ok() { # <url>
  [ "$(curl -sIL -o /dev/null -w '%{http_code}' "$1")" = 200 ]
}

printf '%s' "$PUBKEY_B64" | base64 -d > "$tmp/pub.pub"

curl -fsSL "$FEED" -o "$tmp/latest.json" || skip "cannot fetch $FEED"
version=$(jq -r '.version // empty' "$tmp/latest.json")
[ -n "$version" ] || skip "feed has no version"

current=$(jq -r '.version' "$root/sources.json")
placeholder=$(jq -r '[.. | .hash? // empty] | map(select(test("^sha256-A+=$"))) | length' "$root/sources.json")
if [ "$version" = "$current" ] && [ "$placeholder" = 0 ]; then
  echo "already at $version"
  exit 0
fi

# fetch_verified <url> <sig file>: prefetch, verify, print the SRI hash.
fetch_verified() {
  # The CDN file names contain spaces, which a store path name cannot hold.
  name=$(basename "$1" | sed 's/%20/-/g')
  info=$(nixcmd store prefetch-file --json --name "$name" "$1") || return 1
  path=$(printf '%s' "$info" | jq -r '.storePath')
  minisign_run -V -m "$path" -p "$tmp/pub.pub" -x "$2" >&2 || return 1
  printf '%s' "$info" | jq -r '.hash'
}

# entry <sources.json system> <feed key> <deb arch>
entry() {
  sys=$1
  feedkey=$2
  debarch=$3

  url=$(jq -r --arg k "$feedkey" '.platforms[$k].url // empty' "$tmp/latest.json")
  [ -n "$url" ] || skip "feed has no $feedkey entry"
  case "$url" in
    */"$version"/*) ;;
    *) skip "$feedkey url is not under version $version" ;;
  esac
  # The feed holds the base64 form of the AppImage .sig. The CDN has no separate .sig file.
  sig=$(jq -r --arg k "$feedkey" '.platforms[$k].signature // empty' "$tmp/latest.json")
  [ -n "$sig" ] || skip "feed has no signature for $feedkey"
  printf '%s' "$sig" | base64 -d > "$tmp/$sys.appimage.sig"

  durl=$(deb_url "$url" "$debarch")
  dsig=$(deb_sig_url "$durl")
  http_ok "$url" || skip "$url is not published yet"
  http_ok "$durl" || skip "$durl is not published yet"
  http_ok "$dsig" || skip "$dsig is not published yet"
  curl -fsSL "$dsig" | base64 -d > "$tmp/$sys.deb.sig" || skip "cannot read $dsig"

  ahash=$(fetch_verified "$url" "$tmp/$sys.appimage.sig") || skip "AppImage check failed for $sys"
  dhash=$(fetch_verified "$durl" "$tmp/$sys.deb.sig") || skip ".deb check failed for $sys"

  jq -n --arg au "$url" --arg ah "$ahash" --arg du "$durl" --arg dh "$dhash" \
    '{appimage: {url: $au, hash: $ah}, deb: {url: $du, hash: $dh}}' > "$tmp/$sys.json"
}

entry x86_64-linux linux-x86_64 amd64
entry aarch64-linux linux-aarch64 arm64

jq -n --arg version "$version" \
  --slurpfile x "$tmp/x86_64-linux.json" --slurpfile a "$tmp/aarch64-linux.json" \
  '{version: $version, "x86_64-linux": $x[0], "aarch64-linux": $a[0]}' > "$tmp/sources.json"

# Write the whole file in one step. A partial sources.json never lands.
mv "$tmp/sources.json" "$root/sources.json.new"
mv "$root/sources.json.new" "$root/sources.json"
echo "sources.json now at version $version"
