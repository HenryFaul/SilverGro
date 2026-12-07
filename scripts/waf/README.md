# SilverGro WAF

AWS WAF web ACL `silvergro-waf` (af-south-1) attached to `silvergro-staging-alb`.
Managed with the AWS CLI via `apply.sh` (this project does not use Terraform).

Rules (`rules.py`): Amazon IP reputation, Common Rule Set, Known Bad Inputs,
SQLi, PHP, and a rate limit of 100 `POST /login` per IP per 5 minutes.
1,241 WCU. Logs: CloudWatch `aws-waf-logs-silvergro`, 30 days, cookies redacted.

```bash
MODE=count ./scripts/waf/apply.sh   # monitor only
MODE=block ./scripts/waf/apply.sh   # enforce
```

`SizeRestrictions_BODY` (8 KB body limit) stays in count even in block mode:
the Trades screen Update posts the whole trade form and exceeds it.

Before switching to block, check what would have been blocked:

```bash
aws logs filter-log-events --profile thomas --region af-south-1 \
  --log-group-name aws-waf-logs-silvergro --filter-pattern '"BLOCK"'
```
