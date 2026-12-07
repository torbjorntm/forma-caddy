#!/bin/sh
# Usage: check-image.sh <image> <platform>
# Runs the image's own checks on one platform: the module is listed, the config validates, the
# dependency list matches deps.txt, and a client over the limit gets 429 with Retry-After.
set -eu
image=$1
platform=$2
root=$(cd "$(dirname "$0")/.." && pwd)

docker run --rm --platform "$platform" "$image" caddy version
docker run --rm --platform "$platform" "$image" caddy list-modules > modules.txt
if ! grep -qx 'http.handlers.rate_limit' modules.txt; then
  echo "rate_limit module missing on $platform" >&2
  exit 1
fi
docker run --rm --platform "$platform" -v "$root/test:/test:ro" "$image" \
  caddy validate --config /test/Caddyfile --adapter caddyfile

docker run --rm --platform "$platform" "$image" caddy build-info \
  | grep -E '^[[:space:]]*(dep|=>)' > got-deps.txt
echo "--- dependency list on $platform ---"
cat got-deps.txt
echo "--- end ---"
if ! diff -u "$root/deps.txt" got-deps.txt; then
  echo "dependency list differs from deps.txt on $platform" >&2
  exit 1
fi

name="forma-caddy-check-$$"
docker run -d --name "$name" --platform "$platform" -p 8080:8080 \
  -v "$root/test:/test:ro" "$image" \
  caddy run --config /test/Caddyfile --adapter caddyfile > /dev/null
ready=0
for _ in $(seq 1 60); do
  if curl -fsS -o /dev/null http://127.0.0.1:8080/; then ready=1; break; fi
  sleep 1
done
if [ "$ready" != 1 ]; then
  docker logs "$name" >&2
  docker rm -f "$name" > /dev/null
  echo "caddy did not start on $platform" >&2
  exit 1
fi
first=$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:8080/limited)
second=$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:8080/limited)
curl -s -D headers.txt -o /dev/null http://127.0.0.1:8080/limited
third=$(sed -n '1s/^HTTP\/[0-9.]* \([0-9]*\).*/\1/p' headers.txt)
docker rm -f "$name" > /dev/null
echo "limit probe on $platform: $first $second $third"
if [ "$first" != 200 ] || [ "$second" != 200 ] || [ "$third" != 429 ]; then
  echo "rate limit did not behave on $platform" >&2
  exit 1
fi
if ! grep -qi '^retry-after: *[0-9]' headers.txt; then
  echo "429 has no Retry-After on $platform" >&2
  exit 1
fi
echo "checks passed on $platform"
