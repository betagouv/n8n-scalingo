#!/bin/bash
# Web process behind oauth2-proxy. n8n starts first; oauth2-proxy only binds $PORT once n8n
# answers /healthz/readiness. Scalingo switches traffic to a new container when $PORT is bound
# within 60 s: a n8n that does not boot fails the deployment, and the previous containers
# keep running.

set -euo pipefail

N8N_INTERNAL_PORT=8080
BOOT_TIMEOUT="${N8N_BOOT_TIMEOUT:-50}"

upstream="http://127.0.0.1:$N8N_INTERNAL_PORT"
if [ "${OAUTH2_PROXY_UPSTREAMS:-}" != "$upstream" ]; then
  echo " !     OAUTH2_PROXY_UPSTREAMS must be $upstream, got: ${OAUTH2_PROXY_UPSTREAMS:-<unset>}" >&2
  exit 1
fi

pids=()
trap 'kill -TERM "${pids[@]}" 2>/dev/null || true' EXIT
trap 'exit 0' TERM INT

N8N_PORT=$N8N_INTERNAL_PORT scripts/start.sh &
n8n=$!
pids+=("$n8n")

ready() {
  node -e 'fetch(process.argv[1]).then(r => process.exit(r.ok ? 0 : 1), () => process.exit(1))' \
    "$upstream/healthz/readiness"
}
deadline=$((SECONDS + BOOT_TIMEOUT))
until ready; do
  if ! kill -0 "$n8n" 2>/dev/null; then
    echo " !     n8n exited during boot" >&2
    exit 1
  fi
  if [ "$SECONDS" -ge "$deadline" ]; then
    echo " !     n8n not ready after ${BOOT_TIMEOUT}s" >&2
    exit 1
  fi
  sleep 1
done
echo "-----> n8n ready after ${SECONDS}s, starting oauth2-proxy"

/app/bin/start_oauth2_proxy.sh &
pids+=($!)

# Either process exiting takes the container down, so that Scalingo restarts it.
wait -n
echo " !     n8n or oauth2-proxy exited" >&2
exit 1
