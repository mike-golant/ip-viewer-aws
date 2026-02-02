#!/bin/bash
# Script to extract GitHub secrets from Terraform outputs
# Usage: ./get-github-secrets.sh

set -e

TERRAFORM_DIR="${1:-terraform}"

if [ ! -d "$TERRAFORM_DIR" ]; then
    echo "Error: Terraform directory not found: $TERRAFORM_DIR"
    echo "Usage: $0 [terraform-directory]"
    exit 1
fi

cd "$TERRAFORM_DIR"

# Check if terraform state exists
if [ ! -f "terraform.tfstate" ]; then
    echo "Error: terraform.tfstate not found"
    echo "Please run 'terraform apply' first"
    exit 1
fi

echo "================================================"
echo "GitHub Secrets Configuration"
echo "================================================"
echo ""
echo "Add these secrets to your GitHub repository:"
echo "(Settings → Secrets and variables → Actions)"
echo ""
echo "------------------------------------------------"

# Extract values with error handling
AWS_REGION=$(terraform output -raw aws_region 2>/dev/null || echo "NOT_FOUND")
ECR_REPOSITORY=$(terraform output -raw ecr_repository_name 2>/dev/null || echo "NOT_FOUND")
ECS_CLUSTER=$(terraform output -raw ecs_cluster_name 2>/dev/null || echo "NOT_FOUND")
ECS_SERVICE=$(terraform output -raw ecs_service_name 2>/dev/null || echo "NOT_FOUND")
CLOUDFRONT_ID=$(terraform output -raw cloudfront_distribution_id 2>/dev/null || echo "NOT_FOUND")
ECR_URL=$(terraform output -raw ecr_repository_url 2>/dev/null || echo "NOT_FOUND")

# For OIDC setup
echo "Required Secrets (OIDC Method - Recommended):"
echo "---------------------------------------------"
echo "AWS_REGION: $AWS_REGION"
echo "ECR_REPOSITORY: $ECR_REPOSITORY"
echo "ECS_CLUSTER_NAME: $ECS_CLUSTER"
echo "ECS_SERVICE_NAME: $ECS_SERVICE"
echo "CLOUDFRONT_DISTRIBUTION_ID: $CLOUDFRONT_ID"
echo "AWS_ROLE_ARN: <Your GitHub OIDC role ARN>"
echo ""
echo "Or for IAM User Method:"
echo "---------------------------------------------"
echo "AWS_REGION: $AWS_REGION"
echo "ECR_REPOSITORY: $ECR_REPOSITORY"
echo "ECS_CLUSTER_NAME: $ECS_CLUSTER"
echo "ECS_SERVICE_NAME: $ECS_SERVICE"
echo "CLOUDFRONT_DISTRIBUTION_ID: $CLOUDFRONT_ID"
echo "AWS_ACCESS_KEY_ID: <Your IAM user access key>"
echo "AWS_SECRET_ACCESS_KEY: <Your IAM user secret key>"
echo ""
echo "------------------------------------------------"
echo "Additional Information:"
echo "------------------------------------------------"
echo "ECR Repository URL: $ECR_URL"
echo "AWS Account ID: $(echo $ECR_URL | cut -d'.' -f1 | cut -d'/' -f1)"
echo ""
echo "================================================"
echo "Next Steps:"
echo "================================================"
echo "1. Create IAM role/user with required permissions"
echo "2. Add secrets to GitHub repository"
echo "3. Update workflow file if using IAM user instead of OIDC"
echo "4. Push to main branch to trigger deployment"
echo ""
