#!/usr/bin/env bash
# Creates a local kind cluster with Cilium, Agent Sandbox, OpenShell and the test server.
set -euo pipefail
cd "$(dirname "$0")/.."

CLUSTER="${CLUSTER:-openshell-demo}"
OPENSHELL_VERSION="${OPENSHELL_VERSION:-0.1.14}"
CILIUM_VERSION="${CILIUM_VERSION:-1.20.0}"
AGENT_SANDBOX_VERSION="${AGENT_SANDBOX_VERSION:-v1.0.5}"
CTX="kind-${CLUSTER}"

for t in docker kind kubectl helm openshell; do
  command -v "$t" >/dev/null || { echo "Missing tool: $t" >&2; exit 1; }
done

echo "==> 1/5 kind cluster"
clusters="$(kind get clusters 2>/dev/null || true)"
grep -qx "$CLUSTER" <<<"$clusters" || kind create cluster --name "$CLUSTER" --config manifests/kind.yaml

echo "==> 2/5 Cilium"
helm repo add cilium https://helm.cilium.io/ --force-update >/dev/null
helm --kube-context "$CTX" upgrade --install cilium cilium/cilium --version "$CILIUM_VERSION" \
  -n kube-system --set ipam.mode=kubernetes --set operator.replicas=1 --wait --timeout 10m

echo "==> 3/5 Agent Sandbox"
kubectl --context "$CTX" apply -f "https://github.com/kubernetes-sigs/agent-sandbox/releases/download/${AGENT_SANDBOX_VERSION}/sandbox.yaml"
kubectl --context "$CTX" -n agent-sandbox-system rollout status deployment/agent-sandbox-controller --timeout=5m

echo "==> 4/5 OpenShell ${OPENSHELL_VERSION}"
# Unauthenticated access is for this local demo only. Never use it on a shared cluster.
helm --kube-context "$CTX" upgrade --install openshell oci://quay.io/ai-openshell/charts/openshell \
  --version "$OPENSHELL_VERSION" -n openshell --create-namespace \
  --set server.auth.allowUnauthenticatedUsers=true --set server.telemetryEnabled=false \
  --wait --timeout 10m

echo "==> 5/5 Test server"
kubectl --context "$CTX" apply -f manifests/server.yaml
kubectl --context "$CTX" -n demo rollout status deployment/orders-api --timeout=5m
echo "Ready. Next: ./scripts/test.sh"
