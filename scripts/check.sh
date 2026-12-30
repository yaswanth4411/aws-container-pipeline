#!/usr/bin/env bash
# Confirms that the running service answers and reports the expected version.
# Usage: bash scripts/check.sh GIT_COMMIT
set -euo pipefail
# shellcheck source=scripts/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

expected="${1:?Give the git commit that should be live}"
attempts="${CHECK_ATTEMPTS:-20}"
wait_seconds="${CHECK_WAIT:-6}"

# The task gets a new public address in every deployment, so look it up each time.
find_url() {
  local definition tasks eni address
  definition="$(aws ecs describe-services --cluster "$APP_NAME" --services "$APP_NAME" \
    --query 'services[0].taskDefinition' --output text)" || return 1
  tasks="$(aws ecs list-tasks --cluster "$APP_NAME" --service-name "$APP_NAME" \
    --desired-status RUNNING --query 'taskArns' --output text)" || return 1
  [ -n "$tasks" ] && [ "$tasks" != "None" ] || return 1
  # shellcheck disable=SC2086  # the list is split into separate task names on purpose
  eni="$(aws ecs describe-tasks --cluster "$APP_NAME" --tasks $tasks \
    --query "tasks[?taskDefinitionArn=='$definition'].attachments[].details[?name=='networkInterfaceId'].value | [] | [0]" \
    --output text)" || return 1
  [ -n "$eni" ] && [ "$eni" != "None" ] || return 1
  address="$(aws ec2 describe-network-interfaces --network-interface-ids "$eni" \
    --query 'NetworkInterfaces[0].Association.PublicIp' --output text)" || return 1
  [ -n "$address" ] && [ "$address" != "None" ] || return 1
  echo "http://$address:8080"
}

for ((i = 1; i <= attempts; i++)); do
  if url="$(find_url)" && body="$(curl -fsS -m 5 "$url/version" 2>/dev/null)"; then
    if [[ "$body" == *"\"$expected\""* ]]; then
      echo "LIVE: $url is running $expected"
      if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
        # shellcheck disable=SC2016  # the backticks are Markdown
        printf '### Live\n\n- Address: %s\n- Version: `%s`\n' "$url" "$expected" >>"$GITHUB_STEP_SUMMARY"
      fi
      exit 0
    fi
  fi
  echo "Waiting for $expected ($i/$attempts)"
  sleep "$wait_seconds"
done
echo "The service did not report $expected in time." >&2
exit 1
