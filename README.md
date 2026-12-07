# forma-caddy

[Caddy](https://caddyserver.com) built with the [caddy-ratelimit](https://github.com/mholt/caddy-ratelimit) module, for Forma's deploy recipe: the proxy in front of each customer instance, answering a client that sends too many requests with `429` and `Retry-After`.

The image is built from pinned versions by this repo's workflow on `main` and published to the GitHub Container Registry. Machines pull it by digest, never by tag.

## What is pinned

| Input | Pin | Where |
|---|---|---|
| Caddy | `2.11.7` (the `xcaddy build v2.11.7` argument and both base tags) | `Dockerfile` |
| caddy-ratelimit | commit `5625512f24f6f59d6f64fb3aafe5eecff0b286db` (2026-06-12, "fix(metrics): re-register collectors on each config reload (#102)") | `Dockerfile`, `RATELIMIT_COMMIT` |
| Builder image | `caddy:2.11.7-builder@sha256:c4cd20ea...` (multi-arch index digest) | `Dockerfile`, first `FROM` |
| Final image | `caddy:2.11.7@sha256:36c24ad9...` (multi-arch index digest, the one fs-platform pins as `stack_caddy_image`) | `Dockerfile`, last `FROM` |
| GitHub Actions | full commit SHA with a `# vX.Y.Z` comment | `.github/workflows/image.yml` |

Go modules: xcaddy builds in a throwaway module and resolves versions through the Go proxy, with every download checked against the public checksum database (`GOSUMDB=sum.golang.org`). There is no committed `go.sum`, so the module's own dependencies float to the versions its `go.mod` allows at build time. The Go toolchain is the builder image's.

## Tags

On every push to `main`, CI pushes `ghcr.io/torbjorntm/forma-caddy` tagged `2.11.7-rl-<ratelimit short sha>` and `sha-<repo short sha>`, and prints the digest in the job summary. Pull requests build and check the image but push nothing.

## Checks

CI runs, inside the built image, `caddy list-modules` (must list `http.handlers.rate_limit`) and `caddy validate --config test/Caddyfile --adapter caddyfile`.

## Bumping

Bumps are by hand, in a PR (no Dependabot).

- **caddy-ratelimit:** take the latest commit on the module's default branch (at least two weeks old), change `RATELIMIT_COMMIT` in both places in the `Dockerfile`, and update the table above.
- **Caddy:** change `2.11.7` in the three places in the `Dockerfile`, then both base digests: `docker buildx imagetools inspect caddy:<version>-builder` and `docker buildx imagetools inspect caddy:<version>` give the `Digest:` line of each index. The final image must stay equal to fs-platform's current `stack_caddy_image` base, or be bumped there in the same step.
- **Base images only (security rebuild):** repeat the digest lookup for the same tags.

## How fs-platform uses it

`stack_caddy_image` in fs-platform's stack role points at `ghcr.io/torbjorntm/forma-caddy@sha256:<digest>`. Take the digest from the job summary of the `main` build and change it in a reviewed fs-platform PR. The package is public, so machines pull it by digest without a registry token.
