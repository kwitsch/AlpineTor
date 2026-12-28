#!/usr/bin/env bats
# Uses throwaway keys, nothing is downloaded.

bats_require_minimum_version 1.5.0

setup_file() {
  export GNUPGHOME=$BATS_FILE_TMPDIR/gnupg
  mkdir -m 700 "$GNUPGHOME"
  new_key trusted@example.com never
  new_key other@example.com never
  # valid for one day, ten days ago
  new_key expired@example.com 1d --faked-system-time "$(date -u -d '10 days ago' +%Y%m%dT%H%M%S)"
}

teardown_file() {
  gpgconf --kill all
}

setup() {
  cd "$BATS_TEST_TMPDIR" || return
  verify=$BATS_TEST_DIRNAME/../scripts/verify-tor.sh
  tarball=tor-1.2.3.4.tar.gz
  echo "source" > "$tarball"
  sha256sum "$tarball" > "$tarball.sha256sum"
  { fingerprint trusted@example.com; fingerprint expired@example.com; } > keys.txt
}

# new_key <address> <expiry> [gpg options]
new_key() {
  local address=$1 expiry=$2
  shift 2
  gpg --batch --quiet --passphrase '' "$@" --quick-generate-key "$address" ed25519 sign "$expiry"
}

fingerprint() {
  echo "$(gpg --batch --with-colons --list-keys "$1" | awk -F: '$1 == "fpr" { print $10; exit }') $1"
}

# sign <address> [gpg options]: adds a signature
sign() {
  local address=$1
  shift
  gpg --batch --quiet "$@" --local-user "$address" --detach-sign --output - "$tarball.sha256sum" >> signatures
  gpg --batch --quiet --yes --enarmor --output - signatures |
    sed 's/ARMORED FILE/SIGNATURE/; /^Comment/d' > "$tarball.sha256sum.asc"
}

@test "accepts a release with a trusted signature" {
  sign trusted@example.com
  run -0 "$verify" "$tarball" keys.txt
}

@test "accepts a release when one of several signers is trusted" {
  sign other@example.com
  sign trusted@example.com
  run -0 "$verify" "$tarball" keys.txt
}

@test "rejects a signature of a key that is not in the list" {
  sign other@example.com
  run -1 "$verify" "$tarball" keys.txt
  [[ $output == *"no valid signature of a trusted key"* ]]
}

@test "rejects a signature of an expired key" {
  sign expired@example.com --faked-system-time "$(date -u -d '10 days ago' +%Y%m%dT%H%M%S)"
  run -1 "$verify" "$tarball" keys.txt
  [[ $output == *"no valid signature of a trusted key"* ]]
}

@test "rejects a changed checksum file" {
  sign trusted@example.com
  echo "changed" > "$tarball"
  sha256sum "$tarball" > "$tarball.sha256sum"
  run -1 "$verify" "$tarball" keys.txt
  [[ $output == *"no valid signature of a trusted key"* ]]
}

@test "rejects a changed tarball" {
  sign trusted@example.com
  echo "changed" > "$tarball"
  run ! "$verify" "$tarball" keys.txt
  [[ $output == *FAILED* ]]
}

@test "rejects another signed release under the requested name" {
  sign trusted@example.com
  for suffix in "" .sha256sum .sha256sum.asc; do
    mv "$tarball$suffix" "tor-9.9.9.9.tar.gz$suffix"
  done
  run -1 "$verify" tor-9.9.9.9.tar.gz keys.txt
  [[ $output == *"is not the checksum of tor-9.9.9.9.tar.gz"* ]]
}

@test "rejects a release without a signature" {
  run -1 "$verify" "$tarball" keys.txt
}

@test "the key list has a full fingerprint and an address per line" {
  run -1 grep -vE '^[0-9A-F]{40} [a-z]+@torproject\.org$' "$BATS_TEST_DIRNAME/../scripts/release-keys.txt"
}
