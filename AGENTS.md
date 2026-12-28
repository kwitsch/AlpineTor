# Repository instructions

## Language

Keep this repository entirely in English: all text, code, identifiers, comments, log messages, documentation, commit messages, branch names, pull request titles and descriptions, issues, and review comments. This applies even when the conversation with the user is in another language.

## Project

A container image with a static Tor binary. `README.md` describes how it is used. SimpleTorRelay copies `/usr/local/bin/tor` and `/geoip` from it.

| Path                       | Content                                                              |
| -------------------------- | -------------------------------------------------------------------- |
| `Dockerfile`               | compiles Tor and assembles the image; holds the default Tor version  |
| `scripts/fetch-tor.sh`     | downloads a release and the signing keys, runs during the build      |
| `scripts/verify-tor.sh`    | checks signature and checksum of a release                           |
| `scripts/release-keys.txt` | fingerprint and address of every key that may sign a release         |
| `tests/`                   | bats tests of `verify-tor.sh`                                        |
| `.github/scripts/`         | smoke test of the image, used by CI                                  |

## Commands

```bash
npx --yes bats@1.13.0 tests
shellcheck scripts/*.sh .github/scripts/*.sh tests/*.bats
actionlint
hadolint Dockerfile
docker build -t alpinetor . && .github/scripts/smoke-test.sh alpinetor 0.4.9.18
```

## Behavior to preserve

- Never build from a source that is not verified. `release-keys.txt` contains only keys that the `README.md` of the Tor source lists as release keys. Compare a new fingerprint with that file, not with the key that was downloaded.
- An expired key is not accepted. If a build fails because of that, look for the renewed key; do not weaken the check.
- `/usr/local/bin/tor`, `/geoip`, the entrypoint `tor` and the root user are the public interface. The binary stays static and keeps zstd and LZMA support.
- The scripts in `scripts/` run in the BusyBox shell of Alpine: POSIX `sh` only.

## Tests

- A bug fix starts with a regression test that fails without the fix.
- Logic of the scripts is tested with bats and throwaway keys, without network. What only shows in the image belongs in the smoke test.
- Tests never start a relay. The smoke test runs Tor as a client.
- Fix a linter finding instead of silencing it. An exception names its rule and gives the reason, as in `.hadolint.yaml`.

## CI and releases

- `ci.yml` runs on every pull request and needs no secrets. It compiles every platform on a runner of the same architecture, runs the smoke test on each, and then builds the image for all platforms from the cache, as a release does.
- CI needs `dist.torproject.org`, the key directory of `torproject.org` and the Tor network. An outage of one of them fails it.
- The git tag of a release is the Tor version. To publish a new one: raise `ARG TORVERSION` in the `Dockerfile` through a pull request, then tag the merged commit with exactly this version, for example `0.4.9.18`. `publish.yml` runs the checks with the version of the tag and pushes `<version>` and `latest` to `ghcr.io/kwitsch/alpinetor`. Afterwards SimpleTorRelay needs a release of its own.
- Dependabot updates the Alpine version and the actions, not Tor. The versions of `actionlint`, `hadolint` and `bats` in `ci.yml` are raised by hand.

## Commits and pull requests

- Do not commit to `main`. Work on a branch and open a pull request.
- State in the description what was tried and what it showed.
- Do not add a `Co-authored-by:` trailer or a `Generated with` footer.
