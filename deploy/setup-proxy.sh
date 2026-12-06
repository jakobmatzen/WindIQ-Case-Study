#!/usr/bin/env bash
# One-time setup of the shared Caddy proxy in /opt/proxy.
# Run as root on the server, from the directory holding deploy/proxy/:
#   bash setup-proxy.sh
# Idempotent. It does not start Caddy: the next deploy does that
# (on a server that already runs another Caddy on 80/443, that one has to go first).
set -euo pipefail
cd "$(dirname "$0")"

docker network inspect web >/dev/null 2>&1 || docker network create web
install -d -o deploy -g deploy /opt/proxy /opt/proxy/sites
# Never overwrite: the proxy belongs to every project on the server.
for f in docker-compose.yml Caddyfile; do
  [ -e "/opt/proxy/$f" ] || install -o deploy -g deploy -m 644 "proxy/$f" /opt/proxy/
done
echo "Shared proxy prepared in /opt/proxy."
