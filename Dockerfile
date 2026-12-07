# Caddy with the caddy-ratelimit module. Every input is pinned; see README.md for how to bump each.

ARG CADDY_VERSION=2.11.7
# Multi-arch index digests of caddy:<version>-builder and caddy:<version>.
ARG CADDY_BUILDER_DIGEST=sha256:c4cd20eaa0b69112fd5d4f721ffc9671687e1d5d0b155c8620cf7546dbef94c0
ARG CADDY_DIGEST=sha256:36c24ad91a7ff7bc4c87fe22bfa8df3c4b18da0773d73fc12ee2c52b98c0bb7e
# caddy-ratelimit: latest commit on its default branch (master) when pinned, committed 2026-06-12.
ARG RATELIMIT_COMMIT=5625512f24f6f59d6f64fb3aafe5eecff0b286db

# Builder: runs on the build machine's own architecture and cross-compiles for each target, so no
# emulation is involved in the Go build.
FROM --platform=$BUILDPLATFORM caddy:${CADDY_VERSION}-builder@${CADDY_BUILDER_DIGEST} AS builder
ARG CADDY_VERSION
ARG RATELIMIT_COMMIT
ARG TARGETOS
ARG TARGETARCH

# xcaddy writes a throwaway Go module, resolves the versions by minimal version selection from the
# go.mod files of the two pinned modules, and checks every download against the public checksum
# database. The defaults are kept on purpose. deps.txt records the resulting module list.
ENV GOSUMDB=sum.golang.org \
    CGO_ENABLED=0
RUN GOOS=${TARGETOS} GOARCH=${TARGETARCH} xcaddy build v${CADDY_VERSION} \
      --with github.com/mholt/caddy-ratelimit@${RATELIMIT_COMMIT} \
      --output /usr/bin/caddy

# Final stage: the upstream caddy:<version> image, which is also what fs-platform pinned before this
# image existed, so that everything but the binary is what the machines already ran.
FROM caddy:${CADDY_VERSION}@${CADDY_DIGEST}
ARG CADDY_VERSION
ARG CADDY_DIGEST
ARG RATELIMIT_COMMIT
ARG SOURCE_REVISION=unknown

COPY --from=builder /usr/bin/caddy /usr/bin/caddy

# These replace the labels inherited from upstream, which would call this image the official Caddy.
LABEL org.opencontainers.image.title="forma-caddy" \
      org.opencontainers.image.vendor="torbjorntm" \
      org.opencontainers.image.version="${CADDY_VERSION}+ratelimit.${RATELIMIT_COMMIT}" \
      org.opencontainers.image.description="Caddy ${CADDY_VERSION} with caddy-ratelimit ${RATELIMIT_COMMIT}" \
      org.opencontainers.image.source="https://github.com/torbjorntm/forma-caddy" \
      org.opencontainers.image.revision="${SOURCE_REVISION}" \
      org.opencontainers.image.licenses="Apache-2.0" \
      org.opencontainers.image.base.name="docker.io/library/caddy:${CADDY_VERSION}" \
      org.opencontainers.image.base.digest="${CADDY_DIGEST}"
