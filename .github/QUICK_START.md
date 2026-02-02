# GitHub Actions CI/CD - Quick Start

⚡ **5-Minute Setup Guide** for automated deployments to AWS ECS

## Prerequisites Checklist

- [ ] Terraform infrastructure is deployed (`terraform apply` completed)
- [ ] AWS CLI is configured with appropriate credentials
- [ ] GitHub repository exists with admin access

## Option 1: Automated Setup (Recommended) ⚡

### Step 1: Run OIDC Setup Script

```bash
cd .github/scripts
./setup-oidc.sh <your-github-org> <your-repo-name> us-east-1
```

**Example:**
```bash
./setup-oidc.sh mycompany ip-viewer us-east-1
```

This creates:
- GitHub OIDC provider in AWS
- IAM role with required permissions
- Trust policy for your repository

**Copy the role ARN from output** (you'll need it in Step 2)

### Step 2: Get GitHub Secrets

```bash
./get-github-secrets.sh ../../terraform
```

This displays all required secret values from your Terraform deployment.

### Step 3: Add Secrets to GitHub

1. Go to: `https://github.com/<your-org>/<your-repo>/settings/secrets/actions`
2. Click **"New repository secret"**
3. Add each secret from Step 2 output:

| Secret Name | Get From |
|------------|----------|
| `AWS_REGION` | Script output |
| `AWS_ROLE_ARN` | Step 1 output |
| `ECR_REPOSITORY` | Script output |
| `ECS_CLUSTER_NAME` | Script output |
| `ECS_SERVICE_NAME` | Script output |
| `CLOUDFRONT_DISTRIBUTION_ID` | Script output |

### Step 4: Test!

```bash
# Make a small change
echo "# CI/CD Test" >> README.md
git add README.md
git commit -m "Test CI/CD pipeline"
git push origin main
```

Watch it deploy at: `https://github.com/<your-org>/<your-repo>/actions`

✅ **Done!** Future pushes to `main` will automatically deploy.

---

## Option 2: IAM User Setup (Simpler, Less Secure)

### Step 1: Create IAM User

```bash
# Create user
aws iam create-user --user-name github-actions-user

# Attach policy
cd .github/iam
aws iam put-user-policy \
  --user-name github-actions-user \
  --policy-name GitHubActionsPermissions \
  --policy-document file://github-actions-policy.json

# Create access keys
aws iam create-access-key --user-name github-actions-user
```

**Save the Access Key ID and Secret Access Key!**

### Step 2: Get Other Values

```bash
cd .github/scripts
./get-github-secrets.sh ../../terraform
```

### Step 3: Update Workflow

Edit `.github/workflows/deploy.yml`:

Comment out OIDC lines (line ~36-38):
```yaml
# role-to-assume: ${{ secrets.AWS_ROLE_ARN }}
# role-session-name: GitHubActionsSession
```

Uncomment IAM user lines (line ~39-40):
```yaml
aws-access-key-id: ${{ secrets.AWS_ACCESS_KEY_ID }}
aws-secret-access-key: ${{ secrets.AWS_SECRET_ACCESS_KEY }}
```

### Step 4: Add Secrets to GitHub

Add these secrets to your repository:

| Secret Name | Value |
|------------|-------|
| `AWS_REGION` | From script output |
| `AWS_ACCESS_KEY_ID` | From Step 1 |
| `AWS_SECRET_ACCESS_KEY` | From Step 1 |
| `ECR_REPOSITORY` | From script output |
| `ECS_CLUSTER_NAME` | From script output |
| `ECS_SERVICE_NAME` | From script output |
| `CLOUDFRONT_DISTRIBUTION_ID` | From script output |

### Step 5: Test

```bash
git add .github/workflows/deploy.yml
git commit -m "Configure CI/CD with IAM user"
git push origin main
```

✅ **Done!**

---

## Verification Checklist

After setup, verify:

1. **GitHub Secrets** ✓
   - [ ] All required secrets are added
   - [ ] No typos in secret names
   - [ ] Values are correct (no spaces/quotes)

2. **Workflow File** ✓
   - [ ] Using correct authentication method (OIDC or IAM user)
   - [ ] Container name matches task definition (`ip-viewer`)

3. **AWS Permissions** ✓
   - [ ] Role/user has all required permissions
   - [ ] OIDC provider exists (if using OIDC)
   - [ ] Trust policy is correct (if using OIDC)

4. **Test Deployment** ✓
   - [ ] Push triggers workflow
   - [ ] Workflow runs without errors
   - [ ] ECS service updates
   - [ ] CloudFront cache invalidates
   - [ ] Application shows changes

---

## Common Issues & Quick Fixes

### ❌ "Could not assume role"

**Fix:**
```bash
# Verify OIDC provider
aws iam list-open-id-connect-providers

# Check role ARN is correct
aws iam get-role --role-name GitHubActionsRole
```

### ❌ "No authorization to access ECR"

**Fix:**
```bash
# Verify policy is attached
aws iam list-role-policies --role-name GitHubActionsRole
aws iam get-role-policy --role-name GitHubActionsRole --policy-name GitHubActionsPermissions
```

### ❌ "Service deployment failed"

**Fix:**
```bash
# Check ECS logs
aws logs tail /ecs/ip-viewer-prod --follow

# Check service events
aws ecs describe-services --cluster ip-viewer-prod --services ip-viewer-prod
```

### ❌ "Invalid GitHub secrets"

**Fix:**
- Re-run `get-github-secrets.sh` to verify values
- Check for extra spaces or quotes
- Ensure secret names match exactly (case-sensitive)

---

## Manual Deployment (Bypass CI/CD)

If you need to deploy without GitHub Actions:

```bash
# Get values
cd terraform
ECR_URL=$(terraform output -raw ecr_repository_url)
CLUSTER=$(terraform output -raw ecs_cluster_name)
SERVICE=$(terraform output -raw ecs_service_name)
DIST_ID=$(terraform output -raw cloudfront_distribution_id)

# Build and push
cd ../app
aws ecr get-login-password | docker login --username AWS --password-stdin $ECR_URL
docker build -t $ECR_URL:manual .
docker push $ECR_URL:manual

# Deploy
aws ecs update-service --cluster $CLUSTER --service $SERVICE --force-new-deployment

# Invalidate cache
aws cloudfront create-invalidation --distribution-id $DIST_ID --paths "/*"
```

---

## Next Steps

Once CI/CD is working:

1. **Add branch protection**
   - Settings → Branches → Add rule for `main`
   - Require pull request reviews
   - Require status checks to pass

2. **Add tests** (before deployment step)
   ```yaml
   - name: Run tests
     run: |
       cd app
       python -m pytest tests/
   ```

3. **Add notifications**
   - Slack webhook for deployment status
   - Email notifications on failure

4. **Setup staging environment**
   - Duplicate infrastructure with `environment = "staging"`
   - Deploy feature branches to staging
   - Merge to main deploys to production

---

## Resources

- **Detailed Setup**: [CICD_SETUP.md](CICD_SETUP.md)
- **Scripts**: [scripts/](scripts/)
- **IAM Policies**: [iam/](iam/)
- **Workflow**: [workflows/deploy.yml](workflows/deploy.yml)

---

## Get Help

If stuck, check in order:

1. This quick start guide
2. [CICD_SETUP.md](CICD_SETUP.md) - detailed guide
3. GitHub Actions logs - detailed error messages
4. CloudWatch logs - application errors
5. AWS Console - service status

---

**Pro Tip:** Use the manual trigger feature in GitHub Actions to test changes without pushing to `main`:
1. Go to Actions tab
2. Select "Deploy to AWS ECS" workflow
3. Click "Run workflow"
4. Select branch and click "Run workflow"
