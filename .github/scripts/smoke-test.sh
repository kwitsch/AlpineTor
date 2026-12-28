#!/usr/bin/env bash
# Runs an image as it is shipped: smoke-test.sh <image> <Tor version>
# Starts Tor as a client only, never as a relay.
set -euo pipefail

image=$1
version=$2
work=$(mktemp -d)

cleanup() {
  local rc=$?
  if [ "$rc" -ne 0 ]; then docker logs client || true; fi
  docker rm -f client > /dev/null 2>&1 || true
  rm -rf "$work"
  exit "$rc"
}
trap cleanup EXIT

fail() {
  echo "::error::$*"
  exit 1
}

echo "Version and compression libraries"
output=$(docker run --rm "$image" --version)
echo "$output"
grep -qF "Tor version $version." <<< "$output" || fail "not Tor $version"
if grep -qE '(Liblzma|Libzstd) N/A' <<< "$output"; then fail "a compression library is missing"; fi

# No DNS server: Tor needs none, and the health check must not ask one.
echo "Client with the default configuration becomes healthy"
docker run -d --name client --dns 127.0.0.1 --health-interval 5s --health-retries 60 "$image" > /dev/null
for _ in $(seq 60); do
  health=$(docker inspect --format '{{.State.Health.Status}}' client)
  if [ "$health" != starting ]; then break; fi
  sleep 5
done
[ "$health" = healthy ] || fail "container is $health"

echo "The binary runs outside of the image"
docker cp client:/usr/local/bin/tor "$work/tor"
"$work/tor" --version > /dev/null || fail "tor is not a static binary"

echo "Tor accepts /geoip"
docker run --rm "$image" --GeoIPFile /geoip --verify-config | grep -xF 'Configuration was valid'
docker run --rm --entrypoint grep "$image" -qm1 '^[0-9]' /geoip || fail "/geoip has no entries"

echo "Stop on SIGTERM"
docker stop -t 10 client > /dev/null
code=$(docker inspect --format '{{.State.ExitCode}}' client)
[ "$code" = 0 ] || fail "exit code $code after SIGTERM"
