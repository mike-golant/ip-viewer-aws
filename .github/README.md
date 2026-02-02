# GitHub Actions CI/CD

This directory contains the GitHub Actions workflows and setup scripts for automated deployment to AWS ECS.

## Directory Structure

```
.github/
├── workflows/
│   └── deploy.yml              # Main deployment workflow
├── scripts/
│   ├── get-github-secrets.sh   # Extract secrets from Terraform outputs
│   └── setup-oidc.sh           # Automated OIDC provider setup
├── iam/
│   ├── github-actions-policy.json    # IAM permissions policy
│   └── oidc-trust-policy.json        # OIDC trust policy template
├── CICD_SETUP.md               # Detailed setup guide
└── README.md                   # This file
```

## Quick Start

### 1. Deploy Infrastructure First

Before setting up CI/CD, ensure your Terraform infrastructure is deployed:

```bash
cd terraform
terraform init
terraform plan
terraform apply
```

### 2. Choose Authentication Method

#### Option A: OIDC (Recommended - No Long-Lived Credentials)

Run the automated setup script:

```bash
cd .github/scripts
./setup-oidc.sh <your-github-org> <your-repo-name> us-east-1

# Example:
./setup-oidc.sh mycompany ip-viewer us-east-1
```

This will:
- Create/verify GitHub OIDC provider in AWS
- Create IAM role with trust policy
- Attach required permissions
- Display the role ARN for GitHub secrets

#### Option B: IAM User (Simpler for Testing)

1. Create an IAM user in AWS Console
2. Attach the policy from `iam/github-actions-policy.json`
3. Create access keys
4. Update `deploy.yml` to use access keys (see comments in file)

### 3. Configure GitHub Secrets

Extract values from Terraform:

```bash
cd .github/scripts
./get-github-secrets.sh

# Or from the terraform directory:
./get-github-secrets.sh ../terraform
```

Add the displayed values as secrets in your GitHub repository:
- Navigate to: Settings → Secrets and variables → Actions → New repository secret

**Required secrets:**
- `AWS_REGION`
- `ECR_REPOSITORY`
- `ECS_CLUSTER_NAME`
- `ECS_SERVICE_NAME`
- `CLOUDFRONT_DISTRIBUTION_ID`
- `AWS_ROLE_ARN` (for OIDC) OR `AWS_ACCESS_KEY_ID` + `AWS_SECRET_ACCESS_KEY` (for IAM user)

### 4. Test the Pipeline

Push a change to the `main` branch:

```bash
git add .
git commit -m "Test CI/CD pipeline"
git push origin main
```

Watch the workflow in the Actions tab of your GitHub repository.

## Workflow Overview

The `deploy.yml` workflow runs on every push to `main` and performs these steps:

1. **Checkout**: Gets the latest code
2. **Configure AWS**: Authenticates using OIDC or access keys
3. **Login to ECR**: Gets Docker registry credentials
4. **Build & Push**: Builds Docker image and pushes to ECR with commit SHA and `latest` tags
5. **Update Task Definition**: Downloads current task definition and updates with new image
6. **Deploy to ECS**: Registers new task definition and updates ECS service
7. **Wait for Stability**: Ensures deployment succeeded (up to 10 minutes)
8. **Invalidate CloudFront**: Clears CDN cache for immediate updates
9. **Summary**: Displays deployment information

## Scripts

### get-github-secrets.sh

Extracts configuration values from Terraform outputs and displays them in GitHub secrets format.

**Usage:**
```bash
./get-github-secrets.sh [terraform-directory]
```

**Example:**
```bash
cd .github/scripts
./get-github-secrets.sh ../../terraform
```

### setup-oidc.sh

Automates the creation of GitHub OIDC provider and IAM role in AWS.

**Usage:**
```bash
./setup-oidc.sh <github-org> <github-repo> [aws-region]
```

**Example:**
```bash
./setup-oidc.sh mycompany ip-viewer us-east-1
```

**Prerequisites:**
- AWS CLI installed and configured
- AWS credentials with permissions to create IAM resources
- `jq` installed (for JSON processing)

## IAM Policies

### github-actions-policy.json

Contains the minimum required permissions for GitHub Actions to:
- Push images to ECR
- Update ECS task definitions and services
- Pass IAM roles to ECS tasks
- Create CloudFront invalidations

**To create an IAM policy:**
```bash
aws iam create-policy \
  --policy-name GitHubActionsPolicy \
  --policy-document file://iam/github-actions-policy.json
```

### oidc-trust-policy.json

Template for the trust relationship that allows GitHub Actions to assume the IAM role.

**Variables to replace:**
- `ACCOUNT_ID`: Your AWS account ID
- `GITHUB_ORG`: Your GitHub organization name
- `GITHUB_REPO`: Your repository name

The `setup-oidc.sh` script handles this automatically.

## Manual Setup (Without Scripts)

If you prefer manual setup or the scripts don't work in your environment:

### 1. Create OIDC Provider

```bash
aws iam create-open-id-connect-provider \
  --url https://token.actions.githubusercontent.com \
  --client-id-list sts.amazonaws.com \
  --thumbprint-list 6938fd4d98bab03faadb97b34396831e3780aea1
```

### 2. Create IAM Role

```bash
# Create trust policy file (replace ACCOUNT_ID, GITHUB_ORG, GITHUB_REPO)
cat > trust-policy.json <<'EOF'
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "arn:aws:iam::ACCOUNT_ID:oidc-provider/token.actions.githubusercontent.com"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "token.actions.githubusercontent.com:aud": "sts.amazonaws.com"
        },
        "StringLike": {
          "token.actions.githubusercontent.com:sub": "repo:GITHUB_ORG/GITHUB_REPO:ref:refs/heads/main"
        }
      }
    }
  ]
}
EOF

# Create role
aws iam create-role \
  --role-name GitHubActionsRole \
  --assume-role-policy-document file://trust-policy.json
```

### 3. Attach Permissions

```bash
aws iam put-role-policy \
  --role-name GitHubActionsRole \
  --policy-name GitHubActionsPermissions \
  --policy-document file://iam/github-actions-policy.json
```

### 4. Get Role ARN

```bash
aws iam get-role --role-name GitHubActionsRole --query 'Role.Arn' --output text
```

## Troubleshooting

### Workflow fails with "Could not assume role"

**Solution:**
- Verify OIDC provider exists: `aws iam list-open-id-connect-providers`
- Check role trust policy matches your GitHub org/repo
- Ensure `permissions: id-token: write` is set in workflow

### Workflow fails with "No authorization to access ECR"

**Solution:**
- Verify IAM policy is attached to role/user
- Check policy includes `ecr:GetAuthorizationToken`
- Ensure task execution role has ECR permissions

### Deployment succeeds but service doesn't update

**Solution:**
- Check ECS service logs in CloudWatch
- Verify new task definition was created
- Check if old tasks are still running (may indicate health check failures)
- Verify container name in workflow matches task definition

### CloudFront still serving old content

**Solution:**
- Check invalidation status: `aws cloudfront get-invalidation --distribution-id ID --id INVALIDATION_ID`
- Wait 1-5 minutes for propagation
- Try hard refresh in browser (Ctrl+Shift+R)

## Security Best Practices

1. **Never commit secrets**: Use GitHub secrets for all sensitive values
2. **Use OIDC**: Avoid long-lived access keys when possible
3. **Limit permissions**: Use the minimal IAM policy provided
4. **Branch protection**: Require reviews before merging to `main`
5. **Rotate credentials**: If using IAM user, rotate access keys regularly
6. **Audit logs**: Monitor CloudTrail for GitHub Actions activity

## Monitoring

### GitHub Actions

- View workflow runs: Repository → Actions tab
- Check step logs for detailed output
- Review deployment summaries

### AWS Services

```bash
# Check ECS service
aws ecs describe-services \
  --cluster ip-viewer-prod \
  --services ip-viewer-prod

# View recent task definitions
aws ecs list-task-definitions \
  --family-prefix ip-viewer \
  --sort DESC \
  --max-items 5

# Check CloudFront invalidations
aws cloudfront list-invalidations \
  --distribution-id YOUR_DIST_ID \
  --max-items 5
```

### CloudWatch Logs

```bash
# Stream ECS logs
aws logs tail /ecs/ip-viewer-prod --follow
```

## Advanced Configuration

### Adding Environments

To add staging/production environments:

1. Create separate workflows or use environment variables
2. Use GitHub Environments with protection rules
3. Add environment-specific secrets
4. Update workflow to deploy to different ECS clusters

### Rollback

To rollback to a previous version:

```bash
# List recent task definitions
aws ecs list-task-definitions --family-prefix ip-viewer --sort DESC

# Update service to use previous task definition
aws ecs update-service \
  --cluster ip-viewer-prod \
  --service ip-viewer-prod \
  --task-definition ip-viewer-prod:123
```

### Blue/Green Deployment

Consider using AWS CodeDeploy with ECS for zero-downtime blue/green deployments:
- https://docs.aws.amazon.com/codedeploy/latest/userguide/deployment-groups-create-ecs.html

## Additional Resources

- [CICD_SETUP.md](CICD_SETUP.md) - Detailed setup guide
- [GitHub OIDC Documentation](https://docs.github.com/en/actions/deployment/security-hardening-your-deployments/configuring-openid-connect-in-amazon-web-services)
- [AWS ECS GitHub Actions](https://github.com/aws-actions)
- [Terraform Outputs](../terraform/outputs.tf)

## Support

If you encounter issues:
1. Check this README and CICD_SETUP.md
2. Review workflow logs in GitHub Actions
3. Check AWS CloudWatch logs
4. Verify all secrets are correctly set
5. Ensure IAM permissions are complete
