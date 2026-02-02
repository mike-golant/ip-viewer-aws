#!/bin/bash
# Script to set up GitHub OIDC provider and IAM role for GitHub Actions
# Usage: ./setup-oidc.sh <github-org> <github-repo> <aws-region>

set -e

GITHUB_ORG="${1}"
GITHUB_REPO="${2}"
AWS_REGION="${3:-us-east-1}"
ROLE_NAME="GitHubActionsRole"

if [ -z "$GITHUB_ORG" ] || [ -z "$GITHUB_REPO" ]; then
    echo "Usage: $0 <github-org> <github-repo> [aws-region]"
    echo "Example: $0 mycompany myrepo us-east-1"
    exit 1
fi

# Get AWS account ID
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)

echo "================================================"
echo "Setting up GitHub OIDC for AWS"
echo "================================================"
echo "AWS Account ID: $ACCOUNT_ID"
echo "AWS Region: $AWS_REGION"
echo "GitHub Org: $GITHUB_ORG"
echo "GitHub Repo: $GITHUB_REPO"
echo "Role Name: $ROLE_NAME"
echo "================================================"
echo ""

# Check if OIDC provider already exists
PROVIDER_ARN="arn:aws:iam::${ACCOUNT_ID}:oidc-provider/token.actions.githubusercontent.com"
if aws iam get-open-id-connect-provider --open-id-connect-provider-arn "$PROVIDER_ARN" &>/dev/null; then
    echo "✓ OIDC provider already exists: $PROVIDER_ARN"
else
    echo "Creating OIDC provider..."
    # Get GitHub's thumbprint
    THUMBPRINT="6938fd4d98bab03faadb97b34396831e3780aea1"
    
    aws iam create-open-id-connect-provider \
        --url https://token.actions.githubusercontent.com \
        --client-id-list sts.amazonaws.com \
        --thumbprint-list $THUMBPRINT
    
    echo "✓ Created OIDC provider: $PROVIDER_ARN"
fi

echo ""
echo "Creating trust policy..."

# Create trust policy
cat > /tmp/trust-policy.json <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "${PROVIDER_ARN}"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "token.actions.githubusercontent.com:aud": "sts.amazonaws.com"
        },
        "StringLike": {
          "token.actions.githubusercontent.com:sub": "repo:${GITHUB_ORG}/${GITHUB_REPO}:ref:refs/heads/main"
        }
      }
    }
  ]
}
EOF

# Check if role exists
ROLE_ARN="arn:aws:iam::${ACCOUNT_ID}:role/${ROLE_NAME}"
if aws iam get-role --role-name "$ROLE_NAME" &>/dev/null; then
    echo "✓ Role already exists: $ROLE_NAME"
    echo "  Updating trust policy..."
    aws iam update-assume-role-policy \
        --role-name "$ROLE_NAME" \
        --policy-document file:///tmp/trust-policy.json
else
    echo "Creating IAM role..."
    aws iam create-role \
        --role-name "$ROLE_NAME" \
        --assume-role-policy-document file:///tmp/trust-policy.json \
        --description "Role for GitHub Actions CI/CD"
    
    echo "✓ Created IAM role: $ROLE_NAME"
fi

echo ""
echo "Attaching permissions policy..."

# Get the directory where this script is located
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
POLICY_FILE="$SCRIPT_DIR/../iam/github-actions-policy.json"

# Check if policy file exists
if [ ! -f "$POLICY_FILE" ]; then
    echo "Error: Policy file not found: $POLICY_FILE"
    exit 1
fi

# Create or update inline policy
aws iam put-role-policy \
    --role-name "$ROLE_NAME" \
    --policy-name "GitHubActionsPermissions" \
    --policy-document "file://$POLICY_FILE"

echo "✓ Attached permissions policy"

# Clean up
rm /tmp/trust-policy.json

echo ""
echo "================================================"
echo "Setup Complete!"
echo "================================================"
echo ""
echo "Add this to your GitHub secrets:"
echo "AWS_ROLE_ARN: $ROLE_ARN"
echo ""
echo "Make sure the workflow file uses OIDC authentication:"
echo "  - role-to-assume: \${{ secrets.AWS_ROLE_ARN }}"
echo "  - aws-region: $AWS_REGION"
echo ""
echo "Test the configuration by pushing to main branch."
echo "================================================"
