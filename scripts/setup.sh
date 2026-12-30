#!/usr/bin/env bash
# Run once from your computer, signed in to AWS. Creates everything the pipeline needs.
# Usage: bash scripts/setup.sh OWNER/REPO       (the GitHub repository must already exist)
set -euo pipefail
# shellcheck source=scripts/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

repo="${1:-}"
[[ "$repo" =~ ^[A-Za-z0-9-]+/[A-Za-z0-9._-]+$ ]] || fail "Usage: bash scripts/setup.sh OWNER/REPO"
command -v aws >/dev/null || fail "Install the AWS CLI first."
command -v python3 >/dev/null || fail "Install Python 3 first."

if [ -z "${GITHUB_SUBJECT:-}" ]; then
  info="$(curl -fsS "https://api.github.com/repos/$repo")" \
    || fail "GitHub can't find $repo. It must exist and be public. For a private one, set GITHUB_SUBJECT (see README)."
  # Repositories created after 15 July 2026 identify themselves to AWS with numeric IDs.
  GITHUB_SUBJECT="$(printf '%s' "$info" | python3 -c '
import json, sys
r = json.load(sys.stdin)
owner, name = r["full_name"].split("/")
new = r["created_at"] > "2026-07-15T23:59:59Z"
print("%s@%s/%s@%s" % (owner, r["owner"]["id"], name, r["id"]) if new else r["full_name"])')"
fi

account="$(aws sts get-caller-identity --query Account --output text)" || fail "Sign in to AWS first."
echo "AWS account: $account"
echo "Region:      $AWS_REGION"
echo "GitHub:      $GITHUB_SUBJECT"
if [ "${ASSUME_YES:-}" != "1" ]; then
  read -r -p "Create the demo resources here? Type yes: " answer
  [ "$answer" = "yes" ] || fail "Stopped. Nothing was created."
fi

# An account can hold only one GitHub OIDC provider. Reuse it, unless this stack is the one that made it.
provider=""
if ! aws cloudformation describe-stacks --stack-name "$FOUNDATION_STACK" >/dev/null 2>&1; then
  provider="$(aws iam list-open-id-connect-providers --output text \
    --query "OpenIDConnectProviderList[?ends_with(Arn, '/token.actions.githubusercontent.com')].Arn | [0]")"
  [ "$provider" != "None" ] || provider=""
fi

overrides=("AppName=$APP_NAME" "GitHubSubject=$GITHUB_SUBJECT")
[ -z "$provider" ] || overrides+=("ExistingOidcProviderArn=$provider")

aws cloudformation deploy --stack-name "$FOUNDATION_STACK" \
  --template-file "$ROOT/infra/foundation.yml" --capabilities CAPABILITY_IAM \
  --no-fail-on-empty-changeset --parameter-overrides "${overrides[@]}"

role="$(stack_output "$FOUNDATION_STACK" DeployRoleArn)" || fail "The stack has no DeployRoleArn output. Check it in the CloudFormation console."
echo
echo "Done. Add these two variables in GitHub (Settings > Secrets and variables > Actions > Variables):"
echo "  AWS_REGION    $AWS_REGION"
echo "  AWS_ROLE_ARN  $role"
