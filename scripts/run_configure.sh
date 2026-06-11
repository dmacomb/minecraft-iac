#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TERRAFORM_DIR="$ROOT_DIR/terraform"
CONFIG_SCRIPT="$ROOT_DIR/scripts/configure_minecraft.sh"

cd "$TERRAFORM_DIR"

INSTANCE_ID=$(terraform output -raw instance_id)
REGION=$(terraform output -raw aws_region)

echo "Using instance: $INSTANCE_ID"
echo "Using region: $REGION"

echo "Waiting for the instance to appear in AWS Systems Manager..."

for i in {1..30}; do
    STATUS=$(aws ssm describe-instance-information \
        --region "$REGION" \
        --filters "Key=InstanceIds,Values=$INSTANCE_ID" \
        --query "InstanceInformationList[0].PingStatus" \
        --output text 2>/dev/null || true)

    if [ "$STATUS" = "Online" ]; then
        echo "Instance is online in SSM."
        break
    fi

    echo "Current SSM status: $STATUS"
    sleep 10
done

TMP_JSON=$(mktemp)

python3 - "$INSTANCE_ID" "$CONFIG_SCRIPT" > "$TMP_JSON" <<'PY'
import json
import sys
from pathlib import Path

instance_id = sys.argv[1]
script_path = Path(sys.argv[2])
script_content = script_path.read_text()

payload = {
    "DocumentName": "AWS-RunShellScript",
    "InstanceIds": [instance_id],
    "Comment": "Configure Minecraft server",
    "Parameters": {
        "commands": [script_content]
    }
}

print(json.dumps(payload))
PY

COMMAND_ID=$(aws ssm send-command \
    --region "$REGION" \
    --cli-input-json "file://$TMP_JSON" \
    --query "Command.CommandId" \
    --output text)

echo "SSM command started: $COMMAND_ID"
echo "Waiting for command to finish..."

aws ssm wait command-executed \
    --region "$REGION" \
    --command-id "$COMMAND_ID" \
    --instance-id "$INSTANCE_ID"

echo "Command result:"
aws ssm get-command-invocation \
    --region "$REGION" \
    --command-id "$COMMAND_ID" \
    --instance-id "$INSTANCE_ID" \
    --query "{Status:Status,Output:StandardOutputContent,Error:StandardErrorContent}" \
    --output text

rm -f "$TMP_JSON"
EOF
