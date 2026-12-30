#!/usr/bin/env bash
# Deploys one image that is already in ECR, checks it, and restores the old version if the check fails.
# Usage: bash scripts/deploy.sh GIT_COMMIT      deploy that version
#        bash scripts/deploy.sh --previous      go back to the version before the live one
set -euo pipefail
# shellcheck source=scripts/common.sh
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"

target="${1:-}"
repository="$(stack_output "$FOUNDATION_STACK" RepositoryUri)" || fail "Run 'bash scripts/setup.sh' first."
cluster="$(stack_output "$FOUNDATION_STACK" ClusterName)"
subnets="$(stack_output "$FOUNDATION_STACK" Subnets)"
security_group="$(stack_output "$FOUNDATION_STACK" SecurityGroup)"
execution_role="$(stack_output "$FOUNDATION_STACK" ExecutionRoleArn)"

# Both are empty on the first deployment, when the service stack does not exist yet.
live="$(stack_output "$SERVICE_STACK" LiveImageTag 2>/dev/null || true)"
previous="$(stack_output "$SERVICE_STACK" PreviousImageTag 2>/dev/null || true)"

if [ "$target" = "--previous" ]; then
  [ -n "$previous" ] && [ "$previous" != "none" ] || fail "There is no previous version to go back to."
  target="$previous"
fi
[[ "$target" =~ ^[0-9a-f]{40}$ ]] || fail "Give a full 40-character git commit, or --previous."

aws ecr describe-images --repository-name "${repository##*/}" --image-ids "imageTag=$target" >/dev/null \
  || fail "Image $target is not in ECR."

# release TAG PREVIOUS_TAG
release() {
  echo "Deploying $1"
  aws cloudformation deploy --stack-name "$SERVICE_STACK" \
    --template-file "$ROOT/infra/service.yml" --no-fail-on-empty-changeset \
    --parameter-overrides "AppName=$APP_NAME" "RepositoryUri=$repository" \
      "ImageTag=$1" "PreviousImageTag=$2" "ClusterName=$cluster" "Subnets=$subnets" \
      "SecurityGroup=$security_group" "ExecutionRoleArn=$execution_role"
}

if [ "$target" = "$live" ]; then
  release "$target" "${previous:-none}"
else
  release "$target" "${live:-none}"
fi

if bash "$ROOT/scripts/check.sh" "$target"; then
  exit 0
fi

if [ -n "$live" ] && [ "$live" != "$target" ]; then
  echo "The live check failed. Restoring $live"
  release "$live" "${previous:-none}"
  bash "$ROOT/scripts/check.sh" "$live" || fail "The restored version is not answering either. Check the ECS logs."
  fail "$target failed its live check. $live is running again."
fi
fail "$target failed its live check, and there is no older version to restore."
