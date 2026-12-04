#!/usr/bin/env bash
# Provisions a Mac VM from this Linux VM: copies setup-guest.sh to the
# guest and runs it, with the tunnel pointing back here on the port that
# the guest's ~/.ssh/config entry uses.
#
# Usage: scripts/mac-vm/provision.sh HOST [--xcode PATH]
#   HOST     A host from connect.sh (utm-mac-1, utm-mac-2)
#   --xcode  Xcode 27 on the guest, as Xcode.app or a .xip
#            (for example "/Volumes/My Shared Files/Xcode.app")
#
# See docs/mac-vm.md.

set -euo pipefail

[ $# -ge 1 ] || { sed -n '6,9p' "$0" >&2; exit 2; }
host="$1"
shift

here=$(cd "$(dirname "$0")" && pwd)
port=$(ssh -G "$host" | awk '$1 == "port" { print $2 }')
address=$(hostname -I | awk '{ print $1 }')
target="$(id -un)@$address"

echo "Provisioning $host; its tunnel will forward $target:$port to its SSH"
ssh -o BatchMode=yes "$host" 'mkdir -p healthtracker-jobs'
scp -q -o BatchMode=yes "$here/setup-guest.sh" "$host:healthtracker-jobs/setup-guest.sh"
printf -v args '%q ' "$@" --tunnel "$target" --port "$port"
ssh -o BatchMode=yes "$host" "/bin/bash healthtracker-jobs/setup-guest.sh $args"
