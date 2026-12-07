#!/usr/bin/env bash
# Create or update the SilverGro WAF and attach it to the load balancer.
#
#   MODE=count ./scripts/waf/apply.sh   # monitoring only (default)
#   MODE=block ./scripts/waf/apply.sh   # enforce
#
# Idempotent: re-running updates the existing web ACL in place.
# Needs AWS credentials for account 547639878366 (profile "thomas").
set -euo pipefail

export AWS_PROFILE="${AWS_PROFILE:-thomas}"
REGION=af-south-1
NAME=silvergro-waf
ALB_NAME=silvergro-staging-alb
LOG_GROUP=aws-waf-logs-silvergro      # WAF requires the aws-waf-logs- prefix
MODE="${MODE:-count}"
HERE="$(cd "$(dirname "$0")" && pwd)"
RULES="$(MODE=$MODE python3 "$HERE/rules.py")"
VIS='{"SampledRequestsEnabled":true,"CloudWatchMetricsEnabled":true,"MetricName":"silvergro-waf"}'

echo "Mode: $MODE"

# 1. Web ACL (default: allow; the rules decide)
ARN=$(aws wafv2 list-web-acls --scope REGIONAL --region $REGION \
      --query "WebACLs[?Name=='$NAME'].ARN | [0]" --output text)
if [ "$ARN" = "None" ] || [ -z "$ARN" ]; then
  ARN=$(aws wafv2 create-web-acl --cli-binary-format raw-in-base64-out --scope REGIONAL --region $REGION --name $NAME \
        --description "SilverGro CRM - crm2.silvergro.co.za" \
        --default-action Allow={} --rules "$RULES" --visibility-config "$VIS" \
        --query Summary.ARN --output text)
  echo "Created $ARN"
else
  ID=$(aws wafv2 list-web-acls --scope REGIONAL --region $REGION --query "WebACLs[?Name=='$NAME'].Id | [0]" --output text)
  TOKEN=$(aws wafv2 get-web-acl --scope REGIONAL --region $REGION --name $NAME --id "$ID" --query LockToken --output text)
  aws wafv2 update-web-acl --cli-binary-format raw-in-base64-out --scope REGIONAL --region $REGION --name $NAME --id "$ID" --lock-token "$TOKEN" \
      --default-action Allow={} --rules "$RULES" --visibility-config "$VIS" >/dev/null
  echo "Updated $ARN"
fi

# 2. Logging, cookies redacted, kept 30 days
aws logs create-log-group --log-group-name $LOG_GROUP --region $REGION 2>/dev/null || true
aws logs put-retention-policy --log-group-name $LOG_GROUP --retention-in-days 30 --region $REGION
LOG_ARN=$(aws logs describe-log-groups --log-group-name-prefix $LOG_GROUP --region $REGION --query 'logGroups[0].arn' --output text | sed 's/:\*$//')
aws wafv2 put-logging-configuration --region $REGION --logging-configuration \
  "{\"ResourceArn\":\"$ARN\",\"LogDestinationConfigs\":[\"$LOG_ARN\"],\"RedactedFields\":[{\"SingleHeader\":{\"Name\":\"cookie\"}}]}" >/dev/null
echo "Logging to $LOG_GROUP"

# 3. Attach to the load balancer
ALB_ARN=$(aws elbv2 describe-load-balancers --names $ALB_NAME --region $REGION --query 'LoadBalancers[0].LoadBalancerArn' --output text)
CURRENT=$(aws wafv2 get-web-acl-for-resource --resource-arn "$ALB_ARN" --region $REGION --query WebACL.ARN --output text 2>/dev/null || true)
if [ "$CURRENT" != "$ARN" ]; then
  aws wafv2 associate-web-acl --web-acl-arn "$ARN" --resource-arn "$ALB_ARN" --region $REGION
  echo "Attached to $ALB_NAME"
else
  echo "Already attached to $ALB_NAME"
fi
