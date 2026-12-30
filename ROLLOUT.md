# Checklist: from audit to enforce

Move one endpoint at a time. The numbers in brackets are suggestions, so change them to fit your team.

## 1. Find rules that only log
- [ ] Run the CI check on every policy file.
- [ ] For each failure, decide: enforce now, or add a dated exception in `ci/exceptions.yaml`.

## 2. Watch what enforcement would break
- [ ] Keep the endpoint in audit mode for a full work cycle [for example, 1 to 2 weeks].
- [ ] Turn on detailed records: `openshell settings set <sandbox> --key ocsf_json_enabled --value true`
- [ ] Look for `L7_REQUEST audit` in the detailed records. These requests would be blocked in enforce mode.
- [ ] Do not search the short log for `DENIED`. Audit violations appear there as `ALLOWED`.
- [ ] For each one: is it a real need? If yes, add an allow rule. If no, leave it to be blocked.

## 3. Enforce when all of these are true
- [ ] No unexplained `L7_REQUEST audit` records in the last [7 days].
- [ ] The agent's normal tasks were all used during that time.
- [ ] Someone is available to roll back.

Then set `enforcement: enforce` on that endpoint only.

## 4. Prove that it blocks
- [ ] Send one allowed request. The server must receive it.
- [ ] Send one forbidden request to a safe test path. The server must **not** receive it.
- [ ] Check the server's own log, not only the OpenShell log.

## 5. Roll back if
- [ ] A normal agent task fails with `policy_denied`.

To roll back, add the missing allow rule if you can. If not, set the endpoint back to `audit` with a dated exception, so that it is not forgotten.
