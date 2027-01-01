#!/usr/bin/env bash
# Installs the app the way a person does, lets it find and download a newer version, and checks
# that the next time it opens it is the newer one, as on a real computer.
#
#   app/tool/preview.sh && app/tool/update_test.sh
#
# It packs that build twice, looking for updates on this computer. It installs Flawlezz for the user
# and closes the one that is open, so it runs in CI only. On Linux it needs a display, such as from
# xvfb-run.
set -euo pipefail

die() {
  echo "update test: $*" >&2
  exit 1
}

cd "$(dirname "${BASH_SOURCE[0]}")/../.."
port=48213
work=$(mktemp -d)
if command -v cygpath >/dev/null; then work=$(cygpath -m "$work"); fi
app_id=""
server=""
finish() {
  for id in $app_id $server; do kill "$id" 2>/dev/null || true; done
  rm -rf -- "$work" || true
}
trap finish EXIT

# Waits for a condition. A download from this computer and a swap take seconds.
until_true() {
  local what=$1
  shift
  for _ in $(seq 60); do
    if "$@"; then return; fi
    sleep 1
  done
  die "$what did not happen within a minute"
}

case "$(uname -s)" in
  Linux) target=linux ;;
  Darwin) target=macos ;;
  MINGW* | MSYS*) target=windows ;;
  *) die "unsupported system $(uname -s)" ;;
esac
[ -n "${CI:-}" ] || die "this installs Flawlezz, so it runs in CI only"

export UPDATE_FEED=http://127.0.0.1:$port
app/tool/installer.sh 0.0.1 "$work/old"
app/tool/installer.sh 0.0.2 "$work/new"

"$(command -v python || command -v python3)" -m http.server "$port" --bind 127.0.0.1 --directory "$work/new" 2>"$work/asked" &
server=$!

case "$target" in
  linux)
    packages=${XDG_CACHE_HOME:-$HOME/.cache}/com.flawlezz.learner/updates
    installed=$work/Flawlezz.AppImage
    cp "$work/old/Flawlezz.AppImage" "$installed"
    open_app() { "$installed" & app_id=$!; }
    # The AppImage inside the update is the whole app.
    is_new() { ! cmp -s "$installed" "$work/old/Flawlezz.AppImage"; }
    is_open() { pgrep -x learner >/dev/null; }
    close_app() { pkill -x learner; }
    ;;
  macos)
    packages=$HOME/Library/Caches/velopack/Flawlezz/packages
    installed=/Applications/Flawlezz.app
    hdiutil attach -quiet -nobrowse -mountpoint "$work/disk" "$work/old/Flawlezz.dmg"
    ditto "$work/disk/Flawlezz.app" "$installed"
    hdiutil detach -quiet "$work/disk"
    signer() { codesign -d -r- "$installed" 2>/dev/null; }
    old_signer=$(signer)
    open_app() { open "$installed"; }
    is_new() { grep -q '<version>0.0.2</version>' "$installed/Contents/Resources/sq.version"; }
    is_open() { pgrep -x Flawlezz >/dev/null; }
    close_app() { pkill -x Flawlezz; }
    ;;
  windows)
    home=$(cygpath "$LOCALAPPDATA")/Flawlezz
    packages=$home/packages
    "$work/old/Flawlezz-win-Setup.exe" --silent
    open_app() { "$home/current/learner.exe" & }
    is_new() { grep -q '<version>0.0.2</version>' "$home/current/sq.version"; }
    is_open() { tasklist //FI 'IMAGENAME eq learner.exe' | grep -q learner.exe; }
    close_app() { taskkill //F //IM learner.exe >/dev/null; }
    ;;
esac
is_closed() { ! is_open; }
# An update opens the new app for a moment before it opens it for the person.
stays_open() { is_open && sleep 3 && is_open; }
has_download() { compgen -G "$packages/Flawlezz-0.0.2-*full.nupkg" >/dev/null; }

open_app
until_true 'downloading the update' has_download
if is_new; then die "the app changed while it was open"; fi
echo "update test: downloaded while 0.0.1 was open"
close_app
until_true 'closing' is_closed

open_app
until_true 'updating' is_new
until_true 'opening the new version' stays_open
echo "update test: 0.0.2 opened in its place"

if [ "$target" = macos ]; then
  codesign --verify --deep --strict "$installed"
  [ "$(signer)" = "$old_signer" ] || [ -z "${SIGNING_IDENTITY:-}" ] ||
    die "macOS sees the update as another app: $old_signer, then $(signer)"
  signer
fi
close_app
