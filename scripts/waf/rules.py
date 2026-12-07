#!/usr/bin/env python3
"""Emit the SilverGro WAF rules as JSON for `aws wafv2`.

MODE=count  -> every rule only counts (monitoring, nothing blocked)
MODE=block  -> rules block, except the exceptions listed in ALWAYS_COUNT

SizeRestrictions_BODY stays in count permanently: the Trades screen's Update
posts the whole trade form (customers, suppliers, address lists), well over
the Common Rule Set's 8 KB body limit, so blocking it would break saving.
"""
import json, os, sys

MODE = os.environ.get("MODE", "count")
assert MODE in ("count", "block"), "MODE must be count or block"

ALWAYS_COUNT = {"AWSManagedRulesCommonRuleSet": ["SizeRestrictions_BODY"]}

MANAGED = [
    "AWSManagedRulesAmazonIpReputationList",  # known malicious IPs
    "AWSManagedRulesCommonRuleSet",           # OWASP-style common attacks
    "AWSManagedRulesKnownBadInputsRuleSet",   # exploit payloads (Log4j etc.)
    "AWSManagedRulesSQLiRuleSet",             # SQL injection (MySQL backend)
    "AWSManagedRulesPHPRuleSet",              # PHP-specific attacks (Laravel)
]

def vis(name):
    return {"SampledRequestsEnabled": True, "CloudWatchMetricsEnabled": True, "MetricName": name}

rules = []
for prio, group in enumerate(MANAGED):
    stmt = {"ManagedRuleGroupStatement": {"VendorName": "AWS", "Name": group}}
    overrides = [{"Name": r, "ActionToUse": {"Count": {}}} for r in ALWAYS_COUNT.get(group, [])]
    if overrides and MODE == "block":
        stmt["ManagedRuleGroupStatement"]["RuleActionOverrides"] = overrides
    rules.append({
        "Name": group, "Priority": prio, "Statement": stmt,
        "OverrideAction": {"Count": {}} if MODE == "count" else {"None": {}},
        "VisibilityConfig": vis(group),
    })

# Password guessing: more than 100 login attempts from one IP in 5 minutes.
# Scoped to POST /login only, because the whole office likely shares one IP.
rules.append({
    "Name": "LoginRateLimit", "Priority": len(MANAGED),
    "Statement": {"RateBasedStatement": {
        "Limit": 100, "EvaluationWindowSec": 300, "AggregateKeyType": "IP",
        "ScopeDownStatement": {"AndStatement": {"Statements": [
            {"ByteMatchStatement": {"SearchString": "/login", "FieldToMatch": {"UriPath": {}},
                                    "TextTransformations": [{"Priority": 0, "Type": "LOWERCASE"}],
                                    "PositionalConstraint": "EXACTLY"}},
            {"ByteMatchStatement": {"SearchString": "POST", "FieldToMatch": {"Method": {}},
                                    "TextTransformations": [{"Priority": 0, "Type": "NONE"}],
                                    "PositionalConstraint": "EXACTLY"}},
        ]}},
    }},
    "Action": {"Count": {}} if MODE == "count" else {"Block": {}},
    "VisibilityConfig": vis("LoginRateLimit"),
})

json.dump(rules, sys.stdout, indent=2)
