#!/usr/bin/env bash
# Deletes the demo from AWS so that it stops costing money.
set -euo pipefail
# shellcheck source=scripts/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

account="$(aws sts get-caller-identity --query Account --output text)" || fail "Sign in to AWS first."
echo "This deletes $SERVICE_STACK and $FOUNDATION_STACK, with all their images and logs."
echo "AWS account: $account   Region: $AWS_REGION"
if [ "${ASSUME_YES:-}" != "1" ]; then
  read -r -p "Type delete to continue: " answer
  [ "$answer" = "delete" ] || fail "Stopped. Nothing was deleted."
fi

# The service must go first, because it uses the network in the foundation stack.
for stack in "$SERVICE_STACK" "$FOUNDATION_STACK"; do
  echo "Deleting $stack"
  aws cloudformation delete-stack --stack-name "$stack"
  aws cloudformation wait stack-delete-complete --stack-name "$stack"
done
echo "Deleted. Nothing from this demo is left running."
