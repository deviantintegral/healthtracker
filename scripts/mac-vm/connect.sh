#!/usr/bin/env bash
# Sets up this Linux VM's side of the SSH link to the Mac VMs. Run it again
# after a Sandbar reset, which wipes ~/.ssh.
#
# Usage:
#   connect.sh key
#       Creates this VM's key for logging into the guests (if missing) and
#       prints its public key, for the guest's ~/.ssh/authorized_keys.
#   connect.sh host NAME PORT USER
#       Adds a ~/.ssh/config entry: NAME reaches USER on the guest whose
#       tunnel listens on PORT here (utm-mac-1 2222, utm-mac-2 2223).
#   connect.sh authorize PORT 'PUBLIC KEY'
#       Lets a guest's tunnel key log in here, but only to listen on
#       localhost:PORT: no shell, no other forwarding.
#   connect.sh address
#       Prints this VM's address, for the guest's tunnel.
#
# See docs/mac-vm.md.

set -euo pipefail

key="$HOME/.ssh/healthtracker_mac"
config="$HOME/.ssh/config"
authorized="$HOME/.ssh/authorized_keys"

die() { printf 'error: %s\n' "$*" >&2; exit 1; }

mkdir -p "$HOME/.ssh"
chmod 700 "$HOME/.ssh"

case "${1:-}" in
  key)
    [ -f "$key" ] || ssh-keygen -q -t ed25519 -N '' -C "healthtracker-linux-vm" -f "$key"
    cat "$key.pub"
    ;;
  host)
    [ $# -eq 4 ] || die "usage: connect.sh host NAME PORT USER"
    name="$2" port="$3" user="$4"
    if grep -qsE "^Host[[:space:]]+$name\$" "$config"; then
      echo "$config already has Host $name; leaving it as is"
      exit 0
    fi
    # The guest's host key is accepted on first use: the tunnel is the only
    # way to reach this port, and the guest opened it.
    cat >> "$config" <<CONFIG

Host $name
  HostName localhost
  Port $port
  User $user
  IdentityFile $key
  IdentitiesOnly yes
  StrictHostKeyChecking accept-new
  HostKeyAlias $name
CONFIG
    chmod 600 "$config"
    echo "Added Host $name (localhost:$port as $user)"
    ;;
  authorize)
    [ $# -eq 3 ] || die "usage: connect.sh authorize PORT 'PUBLIC KEY'"
    port="$2" pubkey="$3"
    case "$pubkey" in ssh-*|ecdsa-*) ;; *) die "that doesn't look like a public key" ;; esac
    # `port-forwarding` re-enables both directions, so permitopen pins
    # local forwards to the discard port, where nothing listens: the guest
    # can't use this VM to reach anything else.
    line="restrict,port-forwarding,permitlisten=\"localhost:$port\",permitopen=\"127.0.0.1:9\",command=\"/bin/false\" $pubkey"
    if grep -qsF "$pubkey" "$authorized"; then
      echo "That key is already in $authorized; leaving it as is"
      exit 0
    fi
    echo "$line" >> "$authorized"
    chmod 600 "$authorized"
    echo "Authorized the key to listen on localhost:$port only"
    ;;
  address)
    hostname -I | awk '{ print $1 }'
    ;;
  *)
    sed -n '2,18p' "$0" >&2
    exit 2
    ;;
esac
