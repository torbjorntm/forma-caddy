# Caddy with the caddy-ratelimit module. Every input is pinned; see README.md for how to bump each.

# Builder: the official builder image for Caddy 2.11.7 (multi-arch index digest).
FROM caddy:2.11.7-builder@sha256:c4cd20eaa0b69112fd5d4f721ffc9671687e1d5d0b155c8620cf7546dbef94c0 AS builder

# caddy-ratelimit, latest commit on its default branch when pinned (2026-06-12).
ARG RATELIMIT_COMMIT=5625512f24f6f59d6f64fb3aafe5eecff0b286db

# xcaddy writes a throwaway Go module, resolves the module versions through the Go proxy and
# checks every download against the public checksum database. The defaults are kept on purpose.
ENV GOSUMDB=sum.golang.org \
    CGO_ENABLED=0
RUN xcaddy build v2.11.7 \
      --with github.com/mholt/caddy-ratelimit@${RATELIMIT_COMMIT} \
      --output /usr/bin/caddy

# Final stage: exactly the image fs-platform pins as stack_caddy_image today, so that everything but
# the binary is what the machines already run (multi-arch index digest).
FROM caddy:2.11.7@sha256:36c24ad91a7ff7bc4c87fe22bfa8df3c4b18da0773d73fc12ee2c52b98c0bb7e

ARG RATELIMIT_COMMIT=5625512f24f6f59d6f64fb3aafe5eecff0b286db
ARG SOURCE_REVISION=unknown

COPY --from=builder /usr/bin/caddy /usr/bin/caddy

LABEL org.opencontainers.image.source="https://github.com/torbjorntm/forma-caddy" \
      org.opencontainers.image.revision="${SOURCE_REVISION}" \
      org.opencontainers.image.licenses="Apache-2.0" \
      org.opencontainers.image.description="Caddy 2.11.7 with caddy-ratelimit ${RATELIMIT_COMMIT}"
