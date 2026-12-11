#!/bin/bash
# Provisions a macOS 27 UTM guest to build and test HealthTracker over SSH.
# Runs ON the guest (provision.sh copies it there). Safe to run again: each
# step checks what is already done.
#
# macOS ships bash 3.2, so this script avoids bash 4 features.
#
# Usage:
#   setup-guest.sh [--xcode PATH] [--tunnel USER@HOST --port N [--key PATH]]
#
#   --xcode   Xcode 27 to install, as Xcode.app or a .xip (for example from
#             the UTM shared folder, /Volumes/My Shared Files/Xcode.app).
#             Not needed once /Applications/Xcode.app is Xcode 27.
#   --tunnel  The Linux VM to open the reverse tunnel to.
#   --port    The port on the Linux VM that forwards to this guest's SSH.
#   --key     Private key that may log into the Linux VM
#             (default ~/.ssh/healthtracker_tunnel).
#
# See docs/mac-vm.md.

set -euo pipefail

xcode_src=""
tunnel_target=""
tunnel_port=""
tunnel_key="$HOME/.ssh/healthtracker_tunnel"
# CI pins Xcode 27.2 (.github/actions/setup-xcode). Any 27.x is accepted;
# a different minor version only warns.
xcode_major="27"
xcode_ci="27.2"
tunnel_label="ca.furrypaws.healthtracker.tunnel"
jobs_dir="$HOME/healthtracker-jobs"

die() { printf 'error: %s\n' "$*" >&2; exit 1; }
step() { printf '\n==> %s\n' "$*"; }
warn() { printf 'warning: %s\n' "$*" >&2; }

while [ $# -gt 0 ]; do
  case "$1" in
    --xcode) xcode_src="$2"; shift 2 ;;
    --tunnel) tunnel_target="$2"; shift 2 ;;
    --port) tunnel_port="$2"; shift 2 ;;
    --key) tunnel_key="$2"; shift 2 ;;
    -h|--help) sed -n '2,20p' "$0"; exit 0 ;;
    *) die "unknown argument: $1" ;;
  esac
done

if [ -n "$tunnel_target" ] && [ -z "$tunnel_port" ]; then
  die "--tunnel needs --port"
fi

bundle_version() {
  /usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$1/Contents/Info.plist" 2>/dev/null || true
}

step "Checking the guest"
[ "$(uname -s)" = Darwin ] || die "run this on the macOS guest"
[ "$(uname -m)" = arm64 ] || die "expected an Apple silicon guest"
os_major=$(sw_vers -productVersion | cut -d. -f1)
[ "$os_major" -ge "$xcode_major" ] || die "macOS $(sw_vers -productVersion): the app targets macOS 27, so the guest needs macOS 27 or later"
sudo -n true 2>/dev/null || die "passwordless sudo is not set up (see docs/mac-vm.md)"
echo "macOS $(sw_vers -productVersion), user $USER"

step "Keeping the guest awake"
# A sleeping guest drops the tunnel and stalls simulator runs.
sudo pmset -a sleep 0 displaysleep 0 disksleep 0
defaults -currentHost write com.apple.screensaver idleTime -int 0

step "Installing Xcode"
installed=$(bundle_version /Applications/Xcode.app)
case "$installed" in
  "$xcode_major".*) echo "Xcode $installed is already installed" ;;
  *)
    [ -n "$xcode_src" ] || die "no Xcode $xcode_major in /Applications; pass --xcode PATH"
    [ -e "$xcode_src" ] || die "not found: $xcode_src"
    tmp=""
    case "$xcode_src" in
      *.xip)
        tmp=$(mktemp -d /tmp/xcode.XXXXXX)
        echo "Expanding $xcode_src (this takes a while)"
        (cd "$tmp" && xip --expand "$xcode_src")
        for src in "$tmp"/Xcode*.app; do break; done
        [ -d "$src" ] || die "no Xcode.app inside $xcode_src"
        ;;
      *.app) src="$xcode_src" ;;
      *) die "--xcode must be an .app or a .xip" ;;
    esac
    version=$(bundle_version "$src")
    case "$version" in
      "$xcode_major".*) ;;
      *) die "$src is Xcode '${version:-unknown}', not Xcode $xcode_major" ;;
    esac
    sudo rm -rf /Applications/Xcode.app
    if [ -n "$tmp" ]; then
      # Moved, not copied: the .xip expands with APFS compression (about
      # 4 GB instead of 10), and a copy would drop it.
      echo "Moving Xcode $version to /Applications/Xcode.app"
      sudo mv "$src" /Applications/Xcode.app
      rm -rf "$tmp"
    else
      # A copied Xcode.app (ditto -c -k, tar, scp) has lost the .xip's
      # compression, so it takes about 10 GB. Nothing restores it safely
      # on macOS 27: ditto --hfsCompression does nothing on a copy, and
      # compressing with afsctool makes the kernel refuse to load Xcode's
      # signed binaries (killed at launch, "load code signature error 2"),
      # though codesign --verify still passes.
      echo "Copying Xcode $version to /Applications/Xcode.app"
      sudo ditto "$src" /Applications/Xcode.app
    fi
    sudo xattr -dr com.apple.quarantine /Applications/Xcode.app 2>/dev/null || true
    installed="$version"
    ;;
esac
[ "$installed" = "$xcode_ci" ] || warn "Xcode $installed differs from CI's Xcode $xcode_ci"

sudo xcode-select -s /Applications/Xcode.app/Contents/Developer
sudo xcodebuild -license accept
sudo xcodebuild -runFirstLaunch
xcodebuild -version

# iOS for the app's UI tests; watchOS for the watch app's screenshots and
# simulator checks (CI only builds the watch app, so it needs no runtime).
for platform in iOS watchOS; do
  step "Installing the $platform Simulator runtime"
  if xcrun simctl list runtimes available | grep -q "^$platform "; then
    echo "A $platform runtime is already installed"
  else
    # No Apple ID needed for the runtime.
    xcodebuild -downloadPlatform "$platform"
  fi
done
# -downloadPlatform iOS also fetched a device-specific runtime
# (SimRuntime.iOS-27-2-iPhone19-4, another 8 GB) that no simulator uses.
# Keep only runtimes with a purely numeric identifier, as CI's simulator
# picker does.
for image in $(xcrun simctl runtime list -j | jq -r '
    to_entries[]
    | select(.value.runtimeIdentifier | test("SimRuntime\\.(iOS|watchOS)-[0-9]+(-[0-9]+)*$") | not)
    | .key'); do
  echo "Deleting device-specific runtime $image"
  xcrun simctl runtime delete "$image"
done
# Devices left on a deleted runtime.
xcrun simctl delete unavailable
xcrun simctl list runtimes available

step "Allowing tests to run over SSH"
# UI tests drive the app through the logged-in GUI session; these stop
# macOS asking for a password or approval in that session.
sudo DevToolsSecurity -enable
sudo dseditgroup -o edit -a "$USER" -t user _developer
sudo automationmodetool enable-automationmode-without-authentication

step "Installing Homebrew and XcodeGen"
if [ ! -x /opt/homebrew/bin/brew ]; then
  NONINTERACTIVE=1 /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
eval "$(/opt/homebrew/bin/brew shellenv)"
if ! grep -qs 'brew shellenv' "$HOME/.zprofile"; then
  # shellcheck disable=SC2016 # written literally, expanded at login
  echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> "$HOME/.zprofile"
fi
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1
command -v xcodegen >/dev/null || brew install xcodegen
# run.sh syncs with rsync's filter rules, which macOS's bundled openrsync
# doesn't fully support.
[ -x /opt/homebrew/bin/rsync ] || brew install rsync
# macOS ships jq; install it only if this release doesn't.
command -v jq >/dev/null || brew install jq
xcodegen --version
# Homebrew's installer installs the Command Line Tools and switches the
# active developer directory to them, which breaks xcodebuild and simctl.
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer

if [ -n "$tunnel_target" ]; then
  step "Installing the reverse tunnel to $tunnel_target (port $tunnel_port)"
  [ -f "$tunnel_key" ] || die "no tunnel key at $tunnel_key (see docs/mac-vm.md)"
  plist="/Library/LaunchDaemons/$tunnel_label.plist"
  # A LaunchDaemon, so the tunnel is up at boot before anyone logs in.
  # launchd restarts ssh whenever it exits; ExitOnForwardFailure makes it
  # exit (and retry) while the port is still held, for example by the
  # tunnel you started by hand.
  new_plist=$(mktemp /tmp/tunnel-plist.XXXXXX)
  cat > "$new_plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$tunnel_label</string>
  <key>UserName</key><string>$USER</string>
  <key>ProgramArguments</key>
  <array>
    <string>/usr/bin/ssh</string>
    <string>-N</string>
    <string>-i</string><string>$tunnel_key</string>
    <string>-o</string><string>BatchMode=yes</string>
    <string>-o</string><string>ExitOnForwardFailure=yes</string>
    <string>-o</string><string>ServerAliveInterval=30</string>
    <string>-o</string><string>ServerAliveCountMax=3</string>
    <string>-o</string><string>StrictHostKeyChecking=accept-new</string>
    <string>-o</string><string>UserKnownHostsFile=$HOME/.ssh/known_hosts</string>
    <string>-R</string><string>$tunnel_port:localhost:22</string>
    <string>$tunnel_target</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ThrottleInterval</key><integer>30</integer>
  <key>StandardErrorPath</key><string>/tmp/healthtracker-tunnel.log</string>
</dict>
</plist>
PLIST
  plutil -lint "$new_plist"
  # Reload only when something changed: when this script runs over the
  # tunnel, reloading the daemon cuts the connection running it.
  if sudo cmp -s "$new_plist" "$plist" && sudo launchctl print "system/$tunnel_label" >/dev/null 2>&1; then
    echo "Tunnel daemon is already loaded with these settings"
  else
    sudo install -m 644 -o root -g wheel "$new_plist" "$plist"
    sudo launchctl bootout "system/$tunnel_label" 2>/dev/null || true
    sudo launchctl bootstrap system "$plist"
    echo "Tunnel daemon loaded; its log is /tmp/healthtracker-tunnel.log"
  fi
  rm -f "$new_plist"
fi

step "Preparing the job directory"
mkdir -p "$jobs_dir/.lanes/checkouts"
# A guest is provisioned for job lanes when .lanes/ready exists; run.sh only
# uses guests with that marker.
#
# The old scripts used the FILE .ready as their marker. Turn it into a folder
# so a branch with the old scripts can't use this guest: its run.sh only uses
# guests where `test -f .ready` passes, so it reports "not provisioned" and
# exits 75, and its setup-guest.sh can't write the file back (`date > .ready`
# fails on a folder, and set -e stops it). The fix for such a branch is to
# take main.
#
# Old-script jobs already started keep going: each waits for .lock in
# `lockf -t SECONDS .../healthtracker-jobs/.lock /bin/bash .../guest-run.sh`,
# one at a time. So the marker changes first (no new old-script job starts),
# then this waits until every old job has ended, queued ones included, and
# only then writes .lanes/ready. A lane job never runs beside an old job. The
# first wait is at least two minutes, for an old run.sh that passed its
# marker check just before the change and is still syncing.
#
# To go back: rmdir .ready, write the file (date > .ready) and remove
# .lanes/ready.
old_jobs() {
  pgrep -f "^lockf -t [0-9]+ $jobs_dir/\\.lock /bin/bash " >/dev/null
}
if [ ! -f "$jobs_dir/.lanes/ready" ]; then
  if [ ! -d "$jobs_dir/.ready" ]; then
    rm -f "$jobs_dir/.ready"
    mkdir "$jobs_dir/.ready"
    echo "Blocked the old scripts' marker (.ready is now a folder)"
    sleep 120
  fi
  if old_jobs; then
    echo "Waiting for jobs started by the old scripts to finish (they run one at a time)"
    while old_jobs; do sleep 15; done
  fi
fi
date -u +%Y-%m-%dT%H:%M:%SZ > "$jobs_dir/.lanes/ready"

step "Checks"
auto_login=$(defaults read /Library/Preferences/com.apple.loginwindow autoLoginUser 2>/dev/null || true)
if [ "$auto_login" != "$USER" ]; then
  warn "automatic login is not set to $USER. UI tests need a logged-in GUI session after every reboot (docs/mac-vm.md)."
fi
[ "$(xcode-select -p)" = /Applications/Xcode.app/Contents/Developer ] ||
  die "the active developer directory is $(xcode-select -p), not Xcode"
xcrun simctl help >/dev/null || die "simctl doesn't work"
swift --version
echo
echo "Done. $(xcodebuild -version | head -n 1), $(xcodegen --version)"
