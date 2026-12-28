#!/bin/sh
# Downloads the source of a Tor release and verifies it: fetch-tor.sh <version> <directory>
set -eu

scripts=$(dirname "$(realpath "$0")")
tarball=tor-$1.tar.gz
cd "$2"

# GnuPG leaves daemons behind, and a build step does not end while they run.
trap 'gpgconf --kill all' EXIT

for file in "$tarball" "$tarball.sha256sum" "$tarball.sha256sum.asc"; do
  wget "https://dist.torproject.org/$file"
done

# One valid signature is enough, so a key that cannot be loaded is no error yet.
while read -r fingerprint address; do
  gpg --batch --auto-key-locate nodefault,wkd --locate-keys "$address" ||
    echo "key $fingerprint of $address is not available" >&2
done < "$scripts/release-keys.txt"

"$scripts/verify-tor.sh" "$tarball" "$scripts/release-keys.txt"
