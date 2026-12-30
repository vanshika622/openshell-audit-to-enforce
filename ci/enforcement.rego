# Fails when an OpenShell policy has rules that look active but do not block.
# Run: conftest test policies/*.yaml --policy ci --data ci/exceptions.yaml
package main

import rego.v1

# Each network endpoint, with a readable name.
endpoints contains e if {
	some rule_name, rule in input.network_policies
	some i, ep in rule.endpoints
	e := {"rule": rule_name, "ep": ep, "id": sprintf("%s/%s:%v", [rule_name, object.get(ep, "host", "any"), object.get(ep, "port", object.get(ep, "ports", i))])}
}

# These protocols have request rules. "tcp" has none.
inspected(ep) if {
	ep.protocol
	ep.protocol != "tcp"
}

has_request_rules(ep) if ep.rules
has_request_rules(ep) if ep.deny_rules
has_request_rules(ep) if ep.access

# An endpoint may stay in audit mode only if it is listed, with an end date.
excepted(id) if {
	some x in data.audit_exceptions
	x.endpoint == id
	time.now_ns() < time.parse_rfc3339_ns(sprintf("%sT23:59:59Z", [x.until]))
}

# 1. Audit mode: violations are logged and still forwarded.
deny contains msg if {
	some e in endpoints
	inspected(e.ep)
	object.get(e.ep, "enforcement", "audit") != "enforce"
	not excepted(e.id)
	msg := sprintf("%s only logs. Set 'enforcement: enforce', or add a dated exception.", [e.id])
}

# 2. Request rules without a protocol have no effect.
deny contains msg if {
	some e in endpoints
	has_request_rules(e.ep)
	not e.ep.protocol
	msg := sprintf("%s has request rules but no 'protocol', so they have no effect.", [e.id])
}

# 3. No inspection at all. This can be intended, so it is only a warning.
warn contains msg if {
	some e in endpoints
	not e.ep.protocol
	not has_request_rules(e.ep)
	msg := sprintf("%s has no 'protocol': every method and path is allowed.", [e.id])
}

warn contains msg if {
	some e in endpoints
	e.ep.tls == "skip"
	msg := sprintf("%s uses 'tls: skip': OpenShell cannot inspect this traffic.", [e.id])
}
