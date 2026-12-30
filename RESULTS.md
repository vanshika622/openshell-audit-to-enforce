# Results

## 1. Source test: done

The two files in `policies/` were loaded into OpenShell's own Rust code at tag `v0.1.14`. A GET and a DELETE were sent through its real request relay to a fake server.

| Policy | Request | Client got | Server received |
|---|---|---|---|
| audit | GET | `200 OK` | `GET /v1/orders/1` |
| audit | DELETE | `200 OK` | `DELETE /v1/orders/1` |
| enforce | GET | `200 OK` | `GET /v1/orders/1` |
| enforce | DELETE | `403 Forbidden` | nothing |

The log line for the DELETE that went through:

```text
HTTP:DELETE [INFO] ALLOWED DELETE https://orders-api.demo.svc.cluster.local:8080/v1/orders/1 [policy:orders_api engine:l7]
```

The detailed record for the same request says "blocked", although it was forwarded:

```text
L7_REQUEST audit DELETE orders-api.demo.svc.cluster.local:8080/v1/orders/1 reason=DELETE /v1/orders/1 blocked by deny rule
```

**Limits:** this covers the request relay only. It does not test Kubernetes, the sandbox or the network path.

To repeat it (needs Rust 1.95 or newer):

```bash
git clone --depth 1 --branch v0.1.14 https://github.com/ai-openshell/openshell
cd openshell
git apply /path/to/this/repo/source-test/openshell-v0.1.14.patch
POLICY_DIR=/path/to/this/repo/policies cargo test -p openshell-supervisor-network --lib talk_audit_vs_enforce -- --nocapture
```

## 2. Offline checks: done

- `openshell policy lint` v0.1.14 accepts both policies, with no warning about audit mode.
- The CI check passes `enforce.yaml` and fails `audit.yaml`.

## 3. Kubernetes test: not run yet

Run `./scripts/test.sh`, then replace this line with the table it saves in `results/`.
