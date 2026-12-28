#!/bin/sh
# Verifies a Tor release: verify-tor.sh <tarball> <key list>
# <tarball>.sha256sum and <tarball>.sha256sum.asc have to be in the same directory.
# The keys come from the GnuPG key ring, but only a key of the list is accepted.
set -eu

keys=$(realpath "$2")
cd "$(dirname "$1")"
sums=$(basename "$1").sha256sum

# A release has one or more signatures. GOODSIG excludes expired and revoked keys,
# the last field of VALIDSIG is the fingerprint of the primary key.
status=$(gpg --batch --status-fd 1 --verify "$sums.asc" "$sums") || true
signer=$(printf '%s\n' "$status" | awk -v list="$keys" '
  BEGIN { while ((getline line < list) > 0) { split(line, key, " "); trusted[key[1]] = 1 } }
  $2 == "NEWSIG" { good = 0 }
  $2 == "GOODSIG" { good = 1 }
  $2 == "VALIDSIG" && good && ($NF in trusted) { print $NF; exit }
')
if [ -z "$signer" ]; then
  echo "$sums has no valid signature of a trusted key" >&2
  exit 1
fi
echo "$sums is signed by $signer"

# The signed file names the tarball, so another release under this name is rejected as well.
if [ "$(awk '{ print $2 }' "$sums")" != "$(basename "$1")" ]; then
  echo "$sums is not the checksum of $(basename "$1")" >&2
  exit 1
fi
sha256sum -c "$sums"
