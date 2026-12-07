# forma-caddy

[Caddy](https://caddyserver.com) built with the [caddy-ratelimit](https://github.com/mholt/caddy-ratelimit) module, for Forma's deploy recipe: the proxy in front of each customer instance, answering a client that sends too many requests with `429` and `Retry-After`.

The image is built from pinned versions by this repo's workflow on `main` and published to the GitHub Container Registry. Machines pull it by digest, never by tag.
