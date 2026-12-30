# AWS container pipeline

Every change pushed to `main` is tested, built into a Docker image and deployed to Amazon ECS. If a release is bad, the old version comes back.

```mermaid
flowchart LR
  A[Push to main] --> B[Run tests]
  B --> C[Build and test image]
  C --> D[Push to ECR]
  D --> E[Update ECS service]
  E --> F{Live check}
  F -- passes --> G[New version is live]
  F -- fails --> H[Restore old version]
```

## What it shows

- **No stored AWS keys.** GitHub signs in with short-lived credentials (OIDC), and only this repository's `production` environment can use the deploy role.
- **Traceable versions.** Each image is tagged with its git commit, and tags can't be overwritten.
- **Two safety nets.** ECS stops a release whose containers keep failing. After that, the pipeline checks that the live address reports the new version.
- **Infrastructure as code.** The network, registry, cluster, permissions and service are CloudFormation templates.

## How deployments work

| Question | Answer |
|---|---|
| What starts a deployment? | A push to `main`. Pull requests only run the tests. |
| Which version is live? | Open `/version`, or read the summary of the last workflow run. |
| How do I roll back? | **Actions > Roll back > Run workflow.** Leave the box empty for the previous version, or enter a full git commit. |
| How far back can I go? | The last 20 images are kept. |
| Where are the logs? | CloudWatch log group `/ecs/container-pipeline-demo`, kept for 7 days. |

A rollback redeploys the older image. It doesn't change your code, so fix or revert the bad commit before the next push to `main`.

## Set it up

You need an AWS account, the AWS CLI, Python 3 and git.

1. **Create an empty public GitHub repository**, then push this folder to it:

   ```bash
   git init -b main
   git add .
   git commit -m "Container pipeline demo"
   git remote add origin https://github.com/OWNER/REPO.git
   git push -u origin main
   ```

   The tests run now. The deploy job is skipped until step 3 is done.

2. **Create the AWS resources.** Sign in with the AWS CLI, then run:

   ```bash
   bash scripts/setup.sh OWNER/REPO
   ```

   It shows the AWS account and Region, and asks before creating anything. The default Region is Mumbai (`ap-south-1`). To use another, put `AWS_REGION=us-east-1` in front of the command, and use the same one for `destroy.sh`.

3. **Add two variables in GitHub**, under Settings > Secrets and variables > Actions > Variables: `AWS_REGION` and `AWS_ROLE_ARN`. The script prints both values.

4. **Protect production.** Under Settings > Environments, create `production` and allow only the `main` branch to deploy.

5. **Deploy.** Change some text in `app/main.py`, commit and push. The address appears in the workflow summary.

## Cost, and how to delete it

One small Fargate task with a public address costs roughly $0.02 an hour, or about $0.42 a day, at US East list prices in December 2026. Other Regions differ, and storage and logs add a little. **It keeps costing money until you delete it:**

```bash
bash scripts/destroy.sh
```

## Limits of this demo

It leaves out a load balancer to keep the cost low. So it uses plain HTTP, and its address changes with every deployment. For real users, add a load balancer with HTTPS, a domain name, private subnets and at least two tasks.

## Problems and fixes

| Problem | Fix |
|---|---|
| `Not authorized to perform sts:AssumeRoleWithWebIdentity` | The repository name or ID doesn't match the deploy role. Run `setup.sh` again with the right `OWNER/REPO`. Repositories created after 15 July 2026 use a newer ID format, which the script handles. |
| Private repository | Set `GITHUB_SUBJECT` when running `setup.sh`, for example `GITHUB_SUBJECT="OWNER@OWNER_ID/REPO@REPO_ID"`. |
| `ROLLBACK_COMPLETE` after a failed first deployment | Delete the `container-pipeline-demo-service` stack in CloudFormation, then run the workflow again. |
| The live check times out | Open the ECS service, then its logs. |

## Run the tests

```bash
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements-dev.txt
pytest -q
```
