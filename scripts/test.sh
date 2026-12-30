#!/usr/bin/env bash
# Sends the same GET and DELETE under both policies.
# The proof is what the server received, not what the policy or the log says.
set -euo pipefail
cd "$(dirname "$0")/.."

CLUSTER="${CLUSTER:-openshell-demo}"
CTX="kind-${CLUSTER}"
PORT="${PORT:-18080}"
IMAGE="${IMAGE:-nicolaka/netshoot:v0.13}"
API="http://orders-api.demo.svc.cluster.local:8080/v1/orders"
RUN="$(date +%s)"
OUT="results/run-${RUN}.md"
GW="audit-to-enforce"

# Keep CLI settings and certificates inside this folder.
export XDG_CONFIG_HOME="$PWD/.state/config"
CERTS="$XDG_CONFIG_HOME/openshell/gateways/$GW/mtls"
mkdir -p "$CERTS" results
chmod 700 .state

for f in ca.crt tls.crt tls.key; do
  kubectl --context "$CTX" -n openshell get secret openshell-client-tls \
    -o "jsonpath={.data.${f//./\\.}}" | base64 -d >"$CERTS/$f"
done

kubectl --context "$CTX" -n openshell port-forward --address 127.0.0.1 svc/openshell "$PORT:8080" >/dev/null 2>&1 &
PF=$!
cleanup() {
  openshell sandbox delete "audit-$RUN" >/dev/null 2>&1 || true
  openshell sandbox delete "enforce-$RUN" >/dev/null 2>&1 || true
  kill "$PF" 2>/dev/null || true
}
trap cleanup EXIT
sleep 3
openshell gateway remove "$GW" >/dev/null 2>&1 || true
openshell gateway add "https://127.0.0.1:$PORT" --name "$GW" --local >/dev/null
openshell gateway select "$GW" >/dev/null
openshell status

received() { # method id
  local log
  log="$(kubectl --context "$CTX" -n demo logs deployment/orders-api --tail=-1)"
  if grep -qx "RECEIVED $1 /v1/orders/$2" <<<"$log"; then
    echo "yes"
  else
    echo "no"
  fi
}

{
  echo "# Test run"
  echo
  echo "- OpenShell: $(openshell --version)"
  echo "- Date: $(date -u +%Y-%m-%dT%H:%MZ)"
  echo
  echo "| Policy | Request | Client got | Server received it? |"
  echo "|---|---|---|---|"
} >"$OUT"

for MODE in audit enforce; do
  BOX="$MODE-$RUN"
  echo "==> $MODE"
  openshell sandbox create --name "$BOX" --from "$IMAGE" --policy "policies/$MODE.yaml" \
    --no-auto-providers --no-tty -- echo ready
  for METHOD in GET DELETE; do
    ID="$RUN-$MODE-$METHOD"
    CODE="$(openshell sandbox exec -n "$BOX" --no-login-shell -- \
      curl -s -o /dev/null -w '%{http_code}' --max-time 15 -X "$METHOD" "$API/$ID" || true)"
    sleep 1
    echo "| $MODE | $METHOD | ${CODE:-error} | $(received "$METHOD" "$ID") |" | tee -a "$OUT"
  done
  {
    echo
    echo "OpenShell log for \`$MODE\`:"
    echo
    echo '```text'
    openshell logs "$BOX" --since 5m --source sandbox | grep -E "HTTP:|NET:" || echo "(no policy events found)"
    echo '```'
    echo
  } >>"$OUT.$MODE"
done

cat "$OUT.audit" "$OUT.enforce" >>"$OUT"
rm -f "$OUT.audit" "$OUT.enforce"
echo "Saved to $OUT"

# Fail if enforce mode did not do its job.
[ "$(received GET "$RUN-enforce-GET")" = "yes" ] || { echo "FAIL: enforce blocked an allowed GET" >&2; exit 1; }
[ "$(received DELETE "$RUN-enforce-DELETE")" = "no" ] || { echo "FAIL: enforce let the DELETE through" >&2; exit 1; }
echo "PASS: enforce allowed the GET and blocked the DELETE"
