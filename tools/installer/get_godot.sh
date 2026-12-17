#!/usr/bin/env bash
# Godot 4.7.1 for GitHub's machines (release.yml), from the official release, each file checked against the SHA-512 in
# that release's SHA512-SUMS.txt (copied here) every time, also when it came from the cache; a download that doesn't
# match stops the run. Sets GODOT for the next steps.
#   bash tools/installer/get_godot.sh <download folder> [templates]
set -euo pipefail

VERSION=4.7.1-stable
BASE="https://github.com/godotengine/godot/releases/download/$VERSION"
declare -A SHA512=(
  ["Godot_v${VERSION}_linux.x86_64.zip"]=4ccdab7a48eeccbe8819a2fc1f6262f8d72065d98601bcb3743fcbd7ebd39f373758a788ee3293a05ec5b2c48538266c437404312e372225cd2df273945a2de9
  ["Godot_v${VERSION}_win64.exe.zip"]=a6b02c527c18ba9936e63562032701432b2dc57d98d6483ceaccb00fe14af16af5773ae8a55e7b4d614edf121c4d9e420d870f804edb1dac16362298a01ce6c4
  ["Godot_v${VERSION}_export_templates.tpz"]=afcc83d8d3d298038f19c58744a0d660fa75dd4baa33cb55d1011bb2565a2a8c2381728924564cb909e37c205a23f21b521b23bd057993afd43ae4da0b2f9d47
)

dir=$1
if command -v cygpath > /dev/null; then dir=$(cygpath -u "$dir"); fi
mkdir -p "$dir"

checked() {  # <file>
  (cd "$dir" && echo "${SHA512[$1]}  $1" | sha512sum -c -)
}

fetch() {  # <file>: in $dir and checked, or the script stops
  if [ -f "$dir/$1" ] && checked "$1"; then return; fi
  (cd "$dir" && curl -fsSL --retry 5 -o "$1.part" "$BASE/$1")   # (Windows' curl can't read /d/a/... paths)
  mv -f "$dir/$1.part" "$dir/$1"
  checked "$1"
}

unpack() {  # <zip> <folder> [names...]: all of it, or only those. With Python: GitHub's Windows has no unzip
  local py=python3 zip=$1 out=$2
  if command -v cygpath > /dev/null; then py=python; zip=$(cygpath -m "$zip"); out=$(cygpath -m "$out"); fi
  "$py" -I -c 'import sys, zipfile; zipfile.ZipFile(sys.argv[1]).extractall(sys.argv[2], sys.argv[3:] or None)' "$zip" "$out" "${@:3}"
  if [ "$(uname -s)" = Linux ]; then chmod -R u+x "$out"; fi      # (Python leaves the run bit out)
}

to="$dir-unpacked"
mkdir -p "$to"
case "$(uname -s)" in
  Linux) zip="Godot_v${VERSION}_linux.x86_64.zip"; exe="Godot_v${VERSION}_linux.x86_64"
         templates="$HOME/.local/share/godot/export_templates" ;;
  *)     zip="Godot_v${VERSION}_win64.exe.zip"; exe="Godot_v${VERSION}_win64_console.exe"
         templates="$(cygpath -u "$APPDATA")/Godot/export_templates" ;;
esac
fetch "$zip"
unpack "$dir/$zip" "$to"
godot="$to/$exe"
if command -v cygpath > /dev/null; then godot=$(cygpath -m "$godot"); fi
echo "GODOT=$godot" >> "${GITHUB_ENV:-/dev/null}"

if [ "${2:-}" = templates ]; then
  tpz="Godot_v${VERSION}_export_templates.tpz"
  fetch "$tpz"
  # only the two the game is built with
  unpack "$dir/$tpz" "$to" templates/version.txt templates/windows_release_x86_64.exe templates/linux_release.x86_64
  mkdir -p "$templates/${VERSION/-/.}"
  cp -f "$to"/templates/* "$templates/${VERSION/-/.}/"
  ls -l "$templates/${VERSION/-/.}"
fi
echo "Godot: $godot"
