# forma-caddy

[Caddy](https://caddyserver.com) built with the [caddy-ratelimit](https://github.com/mholt/caddy-ratelimit) module, for Forma's deploy recipe: the proxy in front of each customer instance, answering a client that sends too many requests with `429` and `Retry-After`.

The image is built from pinned versions by this repo's workflow on `main` and published to the GitHub Container Registry for `linux/amd64` and `linux/arm64`. Machines pull it by digest, never by tag.

## What is pinned

All version pins are `ARG`s at the top of the `Dockerfile`.

| Input | Pin |
|---|---|
| Caddy | `CADDY_VERSION=2.11.7` (also the xcaddy build target and both base tags) |
| caddy-ratelimit | `RATELIMIT_COMMIT=5625512f24f6f59d6f64fb3aafe5eecff0b286db` (2026-06-12, "fix(metrics): re-register collectors on each config reload (#102)") |
| Builder image | `caddy:2.11.7-builder`, `CADDY_BUILDER_DIGEST` (multi-arch index digest) |
| Final image | `caddy:2.11.7`, `CADDY_DIGEST` (multi-arch index digest) |
| GitHub Actions | full commit SHA with a `# vX.Y.Z` comment, in `.github/workflows/image.yml` |

The Go dependency tree does not float. xcaddy builds in a throwaway module, runs `go get` for the two pinned modules (minimal version selection, so the build list follows from their `go.mod` files), and checks every download against the public checksum database (`GOSUMDB=sum.golang.org`). `deps.txt` records the resulting module list with hashes, taken from `caddy build-info`, and CI fails when the built binary's list differs from it. A bump PR therefore shows every transitive change. The Go toolchain is the builder image's.

The binaries are cross-compiled in the builder stage (`GOOS`/`GOARCH` from `TARGETOS`/`TARGETARCH`, builder on the build machine's own architecture), so no emulation is involved in the build.

## Tags and digests

On a push to `main` that changes the `Dockerfile`, `deps.txt`, `test/` or the workflow, CI builds both platforms once and pushes the result by digest with no tag. It then pulls that digest and runs the checks on each platform, and only then tags it `2.11.7-rl-<ratelimit short sha>` and `sha-<repo short sha>`. The digest appears in the job summary only after the checks pass. Pull requests build and check the image but push nothing.

A tag can move if the same inputs are built again, so never pin by tag.

## Checks

`test/check-image.sh` runs on each platform: `caddy list-modules` must list `http.handlers.rate_limit`, `caddy validate --config test/Caddyfile` must pass, the `caddy build-info` module list must equal `deps.txt`, and the image must serve `test/Caddyfile` and answer the third request to `/limited` within a minute with `429` and a `Retry-After` header. The amd64 checks run natively. The arm64 checks run under QEMU, which only executes the finished binary.

## Bumping

Bumps are by hand, in a PR (no Dependabot). Every bump ends with a review of the `deps.txt` diff.

- **caddy-ratelimit:** take the latest commit on the module's default branch (`master`), at least two weeks old. Check that it is on that branch: `gh api repos/mholt/caddy-ratelimit/compare/<sha>...master --jq .status` must say `behind` or `identical` (a SHA from a fork's pull request can resolve under the parent's URL). Change `RATELIMIT_COMMIT` and the table above.
- **Caddy:** change `CADDY_VERSION`, then both digests: `docker buildx imagetools inspect caddy:<version>-builder` and `docker buildx imagetools inspect caddy:<version>` print the `Digest:` of each index. The final stage is the upstream `caddy:<version>` index digest.
- **Base images only (security rebuild):** repeat the digest lookup for the same tags.
- **Dependency list:** CI prints the new list in the failing check step. Replace `deps.txt` with the printed lines.

## Verifying an image

The attestation is created after the checks and before the tags, so a tagged digest is always attested. Every image pushed from `main` carries a GitHub build-provenance attestation, stored next to it in the registry. Check a digest with:

```
gh attestation verify oci://ghcr.io/torbjorntm/forma-caddy@<digest> -R torbjorntm/forma-caddy --signer-workflow torbjorntm/forma-caddy/.github/workflows/image.yml --source-ref refs/heads/main
```

## How fs-platform uses it

`stack_caddy_image` in fs-platform's stack role points at `ghcr.io/torbjorntm/forma-caddy@sha256:<digest>`. Take the digest only from the job summary of the `main` run for the reviewed commit, and verify its attestation (above) and read the labels with `docker buildx imagetools inspect ghcr.io/torbjorntm/forma-caddy@<digest> --format '{{json (index .Image "linux/amd64").Config.Labels}}'`: `org.opencontainers.image.revision` must be that commit.

The package must be made public once, after the first push, so that machines can pull by digest without a registry token. That is a GitHub setting and needs the founder's go-ahead.
