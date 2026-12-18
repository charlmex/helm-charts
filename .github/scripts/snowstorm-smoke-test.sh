#!/usr/bin/env bash
# CI only: installs the snowstorm chart on a throwaway kind cluster into a namespace that enforces the
# "restricted" Pod Security Standard, runs "helm test", and proves the
# chart's NetworkPolicy keeps other pods away from Elasticsearch.
set -euo pipefail

NS=terminology-helm
RELEASE=snowstorm
dump() {
  echo "::group::Diagnostics"
  kubectl -n "$NS" get all,pvc,networkpolicy -o wide || true
  kubectl -n "$NS" describe pods || true
  kubectl -n "$NS" logs "statefulset/${RELEASE}-es" --all-containers --tail=200 || true
  kubectl -n "$NS" logs "deployment/${RELEASE}-api" --all-containers --tail=200 || true
  kubectl -n "$NS" get events --sort-by=.lastTimestamp || true
  echo "::endgroup::"
}
trap 'dump' ERR
fail() { echo "FAIL: $*" >&2; dump; exit 1; }

kubectl create namespace "$NS"
kubectl label namespace "$NS" \
  pod-security.kubernetes.io/enforce=restricted \
  pod-security.kubernetes.io/warn=restricted

helm install "$RELEASE" charts/snowstorm -n "$NS" \
  -f charts/snowstorm/ci/kind-values.yaml --wait --timeout 15m

helm test "$RELEASE" -n "$NS" --logs

# NetworkPolicy: only this release's Snowstorm pods may reach Elasticsearch.
es_probe() { # $1 = pod name, $2 = component label
  local overrides='{"spec":{"securityContext":{"runAsNonRoot":true,"runAsUser":10001,"seccompProfile":{"type":"RuntimeDefault"}},"containers":[{"name":"probe","image":"curlimages/curl:8.23.0","command":["curl","-sf","-m","5","http://'"$RELEASE"'-es:9200/_cluster/health"],"securityContext":{"allowPrivilegeEscalation":false,"capabilities":{"drop":["ALL"]}}}]}}'
  kubectl -n "$NS" run "$1" --rm -i --restart=Never --quiet \
    --labels="app.kubernetes.io/name=snowstorm,app.kubernetes.io/instance=$RELEASE,app.kubernetes.io/component=$2" \
    --image=curlimages/curl:8.23.0 --overrides="$overrides" >/dev/null 2>&1
}
es_probe es-probe-allowed api || fail "a pod labelled as this release's API could not reach Elasticsearch"
echo "--- NetworkPolicy: API-labelled pod reaches Elasticsearch"
if es_probe es-probe-denied something-else; then
  fail "a non-API pod reached Elasticsearch"
fi
echo "--- NetworkPolicy: other pods are blocked from Elasticsearch"

# The Elasticsearch PVC must survive an uninstall.
helm uninstall "$RELEASE" -n "$NS" --wait
kubectl -n "$NS" get pvc "data-${RELEASE}-es-0" >/dev/null || fail "Elasticsearch PVC was deleted with the release"
echo "--- PVC data-${RELEASE}-es-0 kept after helm uninstall"
echo "Helm smoke test passed"
