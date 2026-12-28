# AlpineTor

[![Publish](https://github.com/kwitsch/AlpineTor/actions/workflows/publish.yml/badge.svg)](https://github.com/kwitsch/AlpineTor/actions/workflows/publish.yml)

Alpine image with a statically linked [Tor](https://www.torproject.org/), compiled from the official source.

- The binary needs no shared libraries (`--enable-static-tor`), so it can be copied into any other Linux image.
- The build accepts only a source release that is signed by a Tor maintainer.
- Platforms: `linux/amd64`, `linux/arm64`, `linux/arm/v7` and `linux/arm/v6`.

## Usage

### As a base for other images

```dockerfile
FROM ghcr.io/kwitsch/alpinetor:latest AS tor

FROM alpine
COPY --from=tor /usr/local/bin/tor /usr/local/bin/tor
COPY --from=tor /geoip /geoip
```

| Path                 | Content                                                            |
| -------------------- | ------------------------------------------------------------------ |
| `/usr/local/bin/tor` | static Tor binary, next to the other Tor tools                      |
| `/geoip`             | IPv4 GeoIP database of the release, for the option `GeoIPFile`     |

[SimpleTorRelay](https://github.com/kwitsch/SimpleTorRelay) is built this way.

### As a Tor client

The entrypoint is `tor`, so arguments of the container are arguments of Tor. Without arguments, Tor runs with its default configuration: a SOCKS proxy on `127.0.0.1:9050` inside the container.

```bash
docker run -d --name tor ghcr.io/kwitsch/alpinetor
docker exec tor curl -s --socks5-hostname 127.0.0.1:9050 https://check.torproject.org/api/ip
```

The health check loads `https://check.torproject.org/` through this SOCKS proxy every 60 seconds. A container that uses another SOCKS port, or none, needs its own health check or `--no-healthcheck`.

Tor runs as root in this image.

## Image tags

The version of the image is the version of Tor.

| Tag             | Content                                   |
| --------------- | ----------------------------------------- |
| `<Tor version>` | this Tor release, for example `0.4.6.10`  |
| `latest`        | most recently published version           |

## Development

```bash
docker build -t alpinetor .                                   # Tor version from the Dockerfile
docker build -t alpinetor --build-arg TORVERSION=0.4.9.18 .   # another version
.github/scripts/smoke-test.sh alpinetor 0.4.9.18
npx --yes bats@1.13.0 tests                                   # tests of the signature check, need GnuPG
```

[AGENTS.md](AGENTS.md) describes the structure, the rules and the release process.

## License

[GPL-2.0](LICENSE)
