# Shared settings and helpers. Loaded by the other scripts.
# shellcheck shell=bash disable=SC2034  # the scripts that load this file use these names
APP_NAME="${APP_NAME:-container-pipeline-demo}"
export AWS_REGION="${AWS_REGION:-ap-south-1}"
export AWS_DEFAULT_REGION="$AWS_REGION"
export AWS_PAGER=""
FOUNDATION_STACK="$APP_NAME-foundation"
SERVICE_STACK="$APP_NAME-service"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

fail() { echo "ERROR: $*" >&2; exit 1; }

# stack_output STACK KEY - prints the value, or fails when the stack or key is missing
stack_output() {
  local value
  value="$(aws cloudformation describe-stacks --stack-name "$1" \
    --query "Stacks[0].Outputs[?OutputKey=='$2'].OutputValue | [0]" --output text)" || return 1
  [ -n "$value" ] && [ "$value" != "None" ] || return 1
  echo "$value"
}
