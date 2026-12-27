#!/usr/bin/env python3
"""Check security-sensitive invariants in rendered Compose JSON from stdin."""
import json
import sys


def fail(message):
    print(f"FAIL: {message}", file=sys.stderr)
    sys.exit(1)


try:
    config = json.load(sys.stdin)
except (ValueError, OSError):
    fail("Could not read rendered Compose JSON.")

services = config.get("services", {})
expected = {"gateway", "campaign-db", "processor-db", "kafka", "campaign", "processor", "email", "frontend"}
if set(services) != expected:
    fail("The service list differs from the reviewed demo stack.")
for name, service in services.items():
    if name != "gateway":
        if service.get("ports"):
            fail(f"{name} must not publish ports.")
        if service.get("network_mode") != "service:gateway":
            fail(f"{name} must share the gateway network namespace.")
ports = {(str(p.get("target")), str(p.get("published")), p.get("protocol", "tcp")) for p in services["gateway"].get("ports", [])}
if ports != {("80", "80", "tcp"), ("443", "443", "tcp")}:
    fail("Only gateway TCP ports 80 and 443 should be published.")
for name, key in [("campaign", "CAMPAIGN_START_BRIDGE_ENABLED"),
                  ("campaign", "CAMPAIGN_PROGRESS_ENABLED"),
                  ("processor", "CAMPAIGN_START_BRIDGE_ENABLED"),
                  ("processor", "PROCESSOR_RECOVERY_ENABLED"),
                  ("email", "EMAIL_CONSUMER_ENABLED"),
                  ("email", "EMAIL_DELIVERY_WORKFLOW_ENABLED"),
                  ("email", "EMAIL_SMTP_ENABLED")]:
    if str(services[name].get("environment", {}).get(key, "")).lower() != "false":
        fail(f"{name}: {key} must be disabled for initial testing.")
print("PASS: initial stack network and disabled-workflow checks")
