# CI/CD Setup Guide

This guide explains how to set up the GitHub Actions CI/CD pipeline for automatic deployment to AWS ECS.

## Overview

The CI/CD pipeline automatically:
1. Builds a Docker image on every push to `main`
2. Pushes the image to Amazon ECR with commit SHA and `latest` tags
3. Updates the ECS task definition with the new image
4. Deploys the updated task definition to ECS
5. Waits for deployment stability
6. Invalidates CloudFront cache

## Required GitHub Secrets

Navigate to your GitHub repository → Settings → Secrets and variables → Actions, then add the following secrets:

### Option 1: OIDC (Recommended - No Long-Lived Credentials)

| Secret Name | Description | Example |
|------------|-------------|---------|
| `AWS_REGION` | AWS region where resources are deployed | `us-east-1` |
| `AWS_ROLE_ARN` | ARN of the IAM role for GitHub OIDC | `arn:aws:iam::123456789012:role/GitHubActionsRole` |
| `ECR_REPOSITORY` | ECR repository name | `ip-viewer` |
| `ECS_CLUSTER_NAME` | ECS cluster name | `ip-viewer-prod` |
| `ECS_SERVICE_NAME` | ECS service name | `ip-viewer-prod` |
| `CLOUDFRONT_DISTRIBUTION_ID` | CloudFront distribution ID | `E1234ABCDEFGH` |

### Option 2: IAM User Access Keys (Simpler for Testing)

If using IAM user credentials instead of OIDC:

1. Comment out the OIDC lines in `.github/workflows/deploy.yml`:
   ```yaml
   # role-to-assume: ${{ secrets.AWS_ROLE_ARN }}
   # role-session-name: GitHubActionsSession
   ```

2. Uncomment the access key lines:
   ```yaml
   aws-access-key-id: ${{ secrets.AWS_ACCESS_KEY_ID }}
   aws-secret-access-key: ${{ secrets.AWS_SECRET_ACCESS_KEY }}
   ```

3. Add these additional secrets:

| Secret Name | Description |
|------------|-------------|
| `AWS_ACCESS_KEY_ID` | IAM user access key ID |
| `AWS_SECRET_ACCESS_KEY` | IAM user secret access key |

## Getting Values from Terraform

After deploying infrastructure with Terraform, get the required values:

```bash
cd terraform

# Get all outputs at once
terraform output

# Or get specific values
terraform output -raw ecr_repository_name
terraform output -raw ecs_cluster_name
terraform output -raw ecs_service_name
terraform output -raw cloudfront_distribution_id
```

Example script to extract all values:

```bash
#!/bin/bash
cd terraform

echo "Add these as GitHub Secrets:"
echo "================================"
echo "AWS_REGION: $(terraform output -raw aws_region || echo 'us-east-1')"
echo "ECR_REPOSITORY: $(terraform output -raw ecr_repository_name)"
echo "ECS_CLUSTER_NAME: $(terraform output -raw ecs_cluster_name)"
echo "ECS_SERVICE_NAME: $(terraform output -raw ecs_service_name)"
echo "CLOUDFRONT_DISTRIBUTION_ID: $(terraform output -raw cloudfront_distribution_id)"
```

## AWS IAM Permissions

### Option 1: OIDC Setup (Recommended)

1. Create an IAM OIDC identity provider in AWS:
   - Provider URL: `https://token.actions.githubusercontent.com`
   - Audience: `sts.amazonaws.com`

2. Create an IAM role with trust policy:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "arn:aws:iam::YOUR_ACCOUNT_ID:oidc-provider/token.actions.githubusercontent.com"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "token.actions.githubusercontent.com:aud": "sts.amazonaws.com"
        },
        "StringLike": {
          "token.actions.githubusercontent.com:sub": "repo:YOUR_GITHUB_ORG/YOUR_REPO:ref:refs/heads/main"
        }
      }
    }
  ]
}
```

3. Attach the permissions policy (see below) to this role

### Option 2: IAM User Setup

Create an IAM user with programmatic access and attach the following policy.

### Required IAM Policy

Attach this policy to either the OIDC role or IAM user:

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "ECRPermissions",
      "Effect": "Allow",
      "Action": [
        "ecr:GetAuthorizationToken",
        "ecr:BatchCheckLayerAvailability",
        "ecr:GetDownloadUrlForLayer",
        "ecr:BatchGetImage",
        "ecr:PutImage",
        "ecr:InitiateLayerUpload",
        "ecr:UploadLayerPart",
        "ecr:CompleteLayerUpload"
      ],
      "Resource": "*"
    },
    {
      "Sid": "ECSPermissions",
      "Effect": "Allow",
      "Action": [
        "ecs:DescribeServices",
        "ecs:DescribeTaskDefinition",
        "ecs:DescribeTasks",
        "ecs:ListTasks",
        "ecs:RegisterTaskDefinition",
        "ecs:UpdateService"
      ],
      "Resource": "*"
    },
    {
      "Sid": "IAMPassRole",
      "Effect": "Allow",
      "Action": "iam:PassRole",
      "Resource": [
        "arn:aws:iam::*:role/*-task-execution-role",
        "arn:aws:iam::*:role/*-task-role"
      ],
      "Condition": {
        "StringEquals": {
          "iam:PassedToService": "ecs-tasks.amazonaws.com"
        }
      }
    },
    {
      "Sid": "CloudFrontPermissions",
      "Effect": "Allow",
      "Action": [
        "cloudfront:CreateInvalidation",
        "cloudfront:GetInvalidation",
        "cloudfront:ListInvalidations"
      ],
      "Resource": "*"
    }
  ]
}
```

## Testing the Pipeline

### Initial Manual Test

1. Make a small change to the application (e.g., update a message in `app/app.py`)
2. Commit and push to the `main` branch:
   ```bash
   git add .
   git commit -m "Test CI/CD pipeline"
   git push origin main
   ```
3. Go to GitHub Actions tab in your repository
4. Watch the workflow execution in real-time
5. Verify successful deployment

### Manual Trigger

You can also trigger the workflow manually:
1. Go to Actions tab in GitHub
2. Select "Deploy to AWS ECS" workflow
3. Click "Run workflow"
4. Select the `main` branch
5. Click "Run workflow"

## Monitoring Deployments

### In GitHub Actions

- View live logs for each step
- Check the deployment summary at the end
- Review artifacts and step outputs

### In AWS Console

1. **ECS Console**:
   - Navigate to your cluster
   - Check service deployments
   - Verify task health

2. **CloudWatch Logs**:
   - Check `/ecs/ip-viewer-prod` log group
   - View application logs from new tasks

3. **CloudFront**:
   - Check invalidation status
   - Monitor cache hit rates

### Using AWS CLI

```bash
# Check ECS service status
aws ecs describe-services \
  --cluster ip-viewer-prod \
  --services ip-viewer-prod

# Check recent tasks
aws ecs list-tasks \
  --cluster ip-viewer-prod \
  --service-name ip-viewer-prod

# Check CloudFront invalidations
aws cloudfront list-invalidations \
  --distribution-id YOUR_DISTRIBUTION_ID
```

## Troubleshooting

### Common Issues

**Issue**: "Error: Could not assume role"
- **Solution**: Verify OIDC provider is configured correctly or switch to IAM user credentials

**Issue**: "Error: No authorization token"
- **Solution**: Check ECR permissions in IAM policy

**Issue**: "Error: Service deployment failed"
- **Solution**: Check ECS task logs in CloudWatch, verify health checks

**Issue**: "Error: Cannot pull container image"
- **Solution**: Verify NAT Gateway configuration in VPC, check ECR permissions on task execution role

**Issue**: Deployment succeeds but old version still showing
- **Solution**: Check CloudFront invalidation status, may need to wait for propagation (1-5 minutes)

### Debugging Steps

1. Check GitHub Actions logs for detailed error messages
2. Verify all GitHub secrets are set correctly
3. Confirm IAM permissions are complete
4. Check CloudWatch logs for application errors
5. Verify ECS task definition was updated with new image
6. Check ALB target group health checks

## Deployment Flow

```
┌─────────────────┐
│  Push to main   │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ Checkout code   │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ Configure AWS   │
│   credentials   │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│  Login to ECR   │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ Build & Push    │
│  Docker Image   │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│   Update ECS    │
│ Task Definition │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│  Deploy to ECS  │
│  Wait for       │
│   Stability     │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│   Invalidate    │
│ CloudFront Cache│
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│ Deployment Done │
└─────────────────┘
```

## Best Practices

1. **Use OIDC**: No long-lived credentials to rotate
2. **Tag images**: Use commit SHA for traceability
3. **Wait for stability**: Ensures deployment succeeded before invalidation
4. **Minimal permissions**: Follow least privilege principle
5. **Monitor logs**: Set up CloudWatch alarms for errors
6. **Test changes**: Use feature branches and merge to main when ready
7. **Rollback strategy**: Keep previous task definitions for quick rollback

## Security Considerations

- Never commit AWS credentials to the repository
- Use GitHub environment secrets for production
- Rotate IAM user access keys regularly (if not using OIDC)
- Restrict IAM permissions to specific resources where possible
- Enable GitHub branch protection on `main` branch
- Require pull request reviews before merging

## Cost Optimization

- Workflow runs on `ubuntu-latest` (GitHub-hosted, included in free tier)
- Consider self-hosted runners for high-frequency deployments
- Monitor GitHub Actions usage minutes
- CloudFront invalidations: First 1,000 paths/month are free

## Next Steps

After initial setup:
1. Consider adding staging environment
2. Add automated tests before deployment
3. Implement blue/green deployment strategy
4. Set up monitoring and alerting
5. Create runbook for rollback procedures
