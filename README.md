# From audit to enforce: does your OpenShell deny rule really block?

An AI agent sends a DELETE request. The OpenShell policy has a deny rule for it, and the policy loads without errors. **The request still reaches the server.**

The reason is one missing line. If `enforcement` is not set, OpenShell uses `audit`: it logs the violation and lets the request pass. This is [documented behaviour](https://docs.nvidia.com/openshell/latest/how-it-works/policies/network-rules), but it is easy to miss.

## Results with OpenShell v0.1.14

| Policy | Request | Client got | Server received it? | Log line says |
|---|---|---|---|---|
| audit (not set) | GET | 200 | Yes | ALLOWED |
| audit (not set) | **DELETE** | **200** | **Yes** | **ALLOWED** |
| enforce | GET | 200 | Yes | ALLOWED |
| enforce | DELETE | 403 | No | DENIED |

These come from a test of OpenShell's own request code, not from a full cluster. See [RESULTS.md](RESULTS.md).

`openshell policy lint` accepts the audit policy with no warning, so this repo adds a CI check.

## What is inside

| Path | Purpose |
|---|---|
| `policies/` | The same policy, with and without `enforcement: enforce` |
| `ci/enforcement.rego` | Open Policy Agent check that fails when a rule only logs |
| `scripts/test.sh` | Sends a GET and a DELETE, and checks what the server received |
| `source-test/` | Runs the same requests through OpenShell's source code |
| `ROLLOUT.md` | Checklist for moving from audit to enforce |

## Try the CI check (1 minute, no cluster)

Install [Conftest](https://www.conftest.dev/install/), then run:

```bash
conftest test policies/enforce.yaml --policy ci --data ci/exceptions.yaml   # passes
conftest test policies/audit.yaml --policy ci --data ci/exceptions.yaml     # fails
```

To use it in your own project, copy the `ci/` folder and point the command at your policy files.

## Run it on Kubernetes

You need Docker, kind, kubectl, Helm and the [OpenShell CLI](https://github.com/ai-openshell/openshell) v0.1.14.

```bash
./scripts/setup.sh     # creates a local cluster
./scripts/test.sh      # runs the test and saves the result in results/
./scripts/cleanup.sh   # deletes the cluster
```

`curl` plays the part of the AI agent, so the result is the same every time and no API key is needed. The setup allows unauthenticated access, so use it only on your own machine.

## Related work

- [OpenShell issue #4470](https://github.com/ai-openshell/openshell/issues/4470): deny rules are not enforced in audit mode
- [Sorami's test of OpenShell v0.1.2](https://sorami.com.au/research/nvidia-openshell-agent-sandbox-test/), which reported the same audit behaviour
- [nirmata/demo-openshell](https://github.com/nirmata/demo-openshell), which the cluster setup steps are based on

## License

Apache 2.0
