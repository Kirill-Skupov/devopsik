#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
envfile="$HOME/.config/devopsik/monitoring.env"
test -r "$envfile"
if command -v docker.exe >/dev/null; then
  cli=docker.exe
  http=curl.exe
  envpath=$(wslpath -w "$envfile")
else
  cli=docker
  http=curl
  envpath="$envfile"
fi
compose(){ "$cli" compose -p pr6 --env-file "$envpath" -f - "$@" < docker-compose.monitoring.yml; }
compose config -q
tar -C prometheus -cf - Dockerfile prometheus.yml alerts | "$cli" build -q -t devopsik-prometheus:pr6 -
check(){ "$cli" run --rm --entrypoint /bin/promtool devopsik-prometheus:pr6 check "$@"; }
check config /etc/prometheus/prometheus.yml
check rules /etc/prometheus/alerts/nodes.yml /etc/prometheus/alerts/containers.yml
tar -C grafana -cf - Dockerfile provisioning dashboards | "$cli" build -q -t devopsik-grafana:pr6 -
compose up -d --remove-orphans
password=$(sed -n 's/^GRAFANA_PASSWORD=//p' "$envfile" | tr -d '\r')
verify(){
  "$http" -fsS --max-time 5 http://127.0.0.1:9090/api/v1/targets | python3 -c 'import json,sys; a=json.load(sys.stdin)["data"]["activeTargets"]; assert len(a)==4 and all(t["health"]=="up" for t in a)' || return 1
  "$http" -fsS --max-time 5 http://127.0.0.1:9090/api/v1/query?query=pg_up | python3 -c 'import json,sys; assert json.load(sys.stdin)["data"]["result"][0]["value"][1]=="1"' || return 1
  "$http" -fsS --max-time 5 http://127.0.0.1:3000/api/health | python3 -c 'import json,sys; assert json.load(sys.stdin)["database"]=="ok"' || return 1
  printf 'user = "admin:%s"\n' "$password" | "$http" -fsS --config - 'http://127.0.0.1:3000/api/search?type=dash-db' | python3 -c 'import json,sys; assert {"node","docker","postgres"} <= {x["uid"] for x in json.load(sys.stdin)}' || return 1
}
for attempt in {1..30}; do
  if verify 2>/dev/null; then echo "4 targets UP, pg_up=1, Grafana healthy, 3 dashboards available"; exit 0; fi
  sleep 5
done
verify
