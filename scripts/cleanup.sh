#!/usr/bin/env bash
# Deletes the demo cluster and the local CLI settings.
set -euo pipefail
cd "$(dirname "$0")/.."
kind delete cluster --name "${CLUSTER:-openshell-demo}"
rm -rf .state
