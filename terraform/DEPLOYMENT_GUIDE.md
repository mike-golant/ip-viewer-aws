# Quick Deployment Guide

This guide will walk you through deploying the IP Viewer application from scratch.

## Prerequisites Checklist

- [ ] AWS Account with appropriate permissions
- [ ] AWS CLI installed and configured (`aws configure`)
- [ ] Terraform 1.9+ installed (`terraform --version`)
- [ ] Docker installed and running (`docker --version`)
- [ ] Git (for version control)

## Step-by-Step Deployment

### Step 1: Verify Prerequisites

```bash
# Check AWS credentials
aws sts get-caller-identity

# Check Terraform version
terraform --version

# Check Docker
docker --version
```

### Step 2: Clone/Navigate to Project

```bash
cd /path/to/interw
```

### Step 3: Review and Customize Variables (Optional)

```bash
cd terraform

# Option 1: Use defaults (recommended for first deployment)
# No action needed - defaults are set in variables.tf

# Option 2: Customize variables
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your preferred values
```

### Step 4: Initialize Terraform

```bash
terraform init
```

**Expected Output**: "Terraform has been successfully initialized!"

### Step 5: Create ECR Repository First

We need to create the ECR repository before building the Docker image.

```bash
# Plan and apply ECR resources only
terraform plan -target=aws_ecr_repository.this -target=aws_ecr_lifecycle_policy.this

terraform apply -target=aws_ecr_repository.this -target=aws_ecr_lifecycle_policy.this
```

**Expected Output**: ECR repository created

### Step 6: Build and Push Docker Image

```bash
# Get ECR repository URL
ECR_URL=$(terraform output -raw ecr_repository_url)
echo "ECR URL: $ECR_URL"

# Get AWS region
AWS_REGION=$(terraform output -raw aws_region || echo "us-east-1")

# Login to ECR
aws ecr get-login-password --region $AWS_REGION | \
  docker login --username AWS --password-stdin $ECR_URL

# Build Docker image
cd ../app
docker build -t ip-viewer .

# Tag image
docker tag ip-viewer:latest ${ECR_URL}:latest

# Push to ECR
docker push ${ECR_URL}:latest

# Return to terraform directory
cd ../terraform
```

**Expected Output**: Image successfully pushed to ECR

### Step 7: Deploy Full Infrastructure

```bash
# Review the plan
terraform plan

# Apply infrastructure
terraform apply
```

**Confirmation**: Type `yes` when prompted

**Duration**: Approximately 10-15 minutes

**Watch for**:
- VPC creation (1-2 minutes)
- NAT Gateway (2-3 minutes)
- ALB (2-3 minutes)
- ECS Service (2-3 minutes)
- CloudFront distribution (5-10 minutes)

### Step 8: Get Application URL

```bash
# Get CloudFront URL
terraform output cloudfront_url
```

**Example Output**: `https://d1234567890abc.cloudfront.net`

### Step 9: Wait for CloudFront Distribution

CloudFront distributions take 10-15 minutes to fully deploy.

```bash
# Check CloudFront status
aws cloudfront get-distribution \
  --id $(terraform output -raw cloudfront_distribution_id) \
  --query 'Distribution.Status' \
  --output text
```

**Wait for**: Status = "Deployed"

### Step 10: Test the Application

```bash
# Get the CloudFront URL
CLOUDFRONT_URL=$(terraform output -raw cloudfront_url)

# Test with curl
curl $CLOUDFRONT_URL

# Or open in browser
echo "Open in browser: $CLOUDFRONT_URL"
```

**Expected Result**: You should see your IP address displayed

## Verification Checklist

After deployment, verify:

- [ ] CloudFront URL accessible via browser
- [ ] Your IP address is displayed correctly
- [ ] Health check endpoint works: `curl $CLOUDFRONT_URL/health`
- [ ] JSON API works: `curl $CLOUDFRONT_URL/api/ip`
- [ ] ECS tasks are running: Check AWS Console → ECS → Clusters
- [ ] ALB targets are healthy: Check AWS Console → EC2 → Target Groups

## Common Issues & Solutions

### Issue: "Error: No such image"

**Solution**: Build the Docker image first
```bash
cd app
docker build -t ip-viewer .
```

### Issue: "Error acquiring the state lock"

**Solution**: Someone else is running Terraform, or previous run was interrupted
```bash
# Wait and try again, or force unlock (use with caution)
terraform force-unlock <LOCK_ID>
```

### Issue: "ECR authentication token has expired"

**Solution**: Re-authenticate with ECR
```bash
aws ecr get-login-password --region us-east-1 | \
  docker login --username AWS --password-stdin $(terraform output -raw ecr_repository_url)
```

### Issue: ECS tasks fail to start

**Solution**: Check CloudWatch Logs
```bash
aws logs tail /ecs/ip-viewer-prod --follow --region us-east-1
```

Common causes:
- Image not found in ECR (check image was pushed)
- Container crashes on startup (check logs)
- Health check failing (verify /health endpoint)

### Issue: "503 Service Temporarily Unavailable" from CloudFront

**Possible Causes**:
1. CloudFront distribution still deploying (wait 10-15 minutes)
2. ALB has no healthy targets (check ECS tasks)
3. Security group misconfiguration

**Debug**:
```bash
# Check ECS service
aws ecs describe-services \
  --cluster $(terraform output -raw ecs_cluster_name) \
  --services $(terraform output -raw ecs_service_name) \
  --region us-east-1

# Check ALB targets
aws elbv2 describe-target-health \
  --target-group-arn <TARGET_GROUP_ARN> \
  --region us-east-1
```

### Issue: Can't find terraform outputs

**Solution**: Run terraform apply first
```bash
terraform apply
```

## Updating the Application

### Option 1: Update Docker Image Only

```bash
# Make changes to app code
cd app
# Edit app.py

# Build new image
docker build -t ip-viewer .

# Tag with version
ECR_URL=$(cd ../terraform && terraform output -raw ecr_repository_url)
docker tag ip-viewer:latest ${ECR_URL}:v1.0.1

# Push to ECR
aws ecr get-login-password --region us-east-1 | \
  docker login --username AWS --password-stdin $ECR_URL
docker push ${ECR_URL}:v1.0.1

# Update ECS to use new image
cd ../terraform
terraform apply -var="container_image=${ECR_URL}:v1.0.1"
```

### Option 2: Force New Deployment (Same Image)

```bash
# Useful when you pushed a new version with the same tag
aws ecs update-service \
  --cluster $(terraform output -raw ecs_cluster_name) \
  --service $(terraform output -raw ecs_service_name) \
  --force-new-deployment \
  --region us-east-1
```

## Cost Management

### Check Current Costs

```bash
# View Cost Explorer in AWS Console
# Or use AWS CLI
aws ce get-cost-and-usage \
  --time-period Start=2026-02-01,End=2026-02-28 \
  --granularity MONTHLY \
  --metrics UnblendedCost \
  --group-by Type=TAG,Key=Application
```

### Cost Optimization Tips

1. **Development/Testing**: Destroy when not in use
```bash
terraform destroy
```

2. **Reduce Task Count** (for dev/staging):
```bash
terraform apply -var="desired_count=1"
```

3. **Use Smaller Tasks** (if sufficient):
```bash
terraform apply -var="task_cpu=256" -var="task_memory=512"
```

## Clean Up / Destroy Infrastructure

### Full Cleanup

```bash
cd terraform

# Review what will be deleted
terraform plan -destroy

# Destroy all resources
terraform destroy
```

**Confirmation**: Type `yes` when prompted

**Duration**: 5-10 minutes

**Note**: This will delete:
- All ECS tasks and services
- Load balancer
- CloudFront distribution (may take 10-15 minutes)
- NAT Gateway and Elastic IP
- VPC and subnets
- ECR repository and all images
- CloudWatch log groups

### Selective Cleanup (Keep ECR)

If you want to keep the ECR repository and images:

```bash
# Remove ECR from state (won't delete it)
terraform state rm aws_ecr_repository.this
terraform state rm aws_ecr_lifecycle_policy.this

# Then destroy everything else
terraform destroy
```

## Next Steps

After successful deployment:

1. **Set up CI/CD**: Implement GitHub Actions workflow (see Phase 4 in plan.md)
2. **Custom Domain**: Configure Route 53 and ACM certificate
3. **Monitoring**: Set up CloudWatch alarms and dashboards
4. **Security**: Add WAF rules, enable access logging
5. **Optimization**: Review costs, implement auto-scaling

## Useful Commands Reference

```bash
# Terraform
terraform init              # Initialize
terraform plan              # Preview changes
terraform apply             # Apply changes
terraform destroy           # Destroy all resources
terraform output            # Show all outputs
terraform output ecr_repository_url  # Show specific output
terraform fmt               # Format files
terraform validate          # Validate syntax

# Docker
docker build -t name .      # Build image
docker tag src dest         # Tag image
docker push image           # Push to registry
docker images               # List images

# AWS ECS
aws ecs list-clusters       # List ECS clusters
aws ecs list-services --cluster name  # List services
aws ecs describe-services --cluster name --services svc  # Service details
aws ecs update-service --cluster name --service svc --force-new-deployment

# AWS ECR
aws ecr describe-repositories  # List repositories
aws ecr list-images --repository-name name  # List images
aws ecr get-login-password --region us-east-1  # Get login password

# AWS CloudFront
aws cloudfront list-distributions  # List distributions
aws cloudfront get-distribution --id ID  # Distribution details
aws cloudfront create-invalidation --distribution-id ID --paths "/*"

# AWS Logs
aws logs tail /ecs/ip-viewer-prod --follow  # Tail logs
aws logs describe-log-groups  # List log groups
```

## Support & Resources

- **Terraform Documentation**: https://registry.terraform.io/providers/hashicorp/aws/latest/docs
- **AWS ECS Documentation**: https://docs.aws.amazon.com/ecs/
- **Project README**: See `README.md` in terraform directory
- **Architecture Details**: See `ARCHITECTURE.md` in terraform directory

## Troubleshooting Decision Tree

```
Application not accessible?
│
├─→ CloudFront URL returns 503?
│   ├─→ Distribution Status = "In Progress"? → Wait 10-15 minutes
│   └─→ Distribution Status = "Deployed"?
│       └─→ Check ALB health
│
├─→ ALB has unhealthy targets?
│   ├─→ Check ECS tasks are running
│   ├─→ Check security groups
│   └─→ Check CloudWatch logs
│
└─→ ECS tasks not starting?
    ├─→ Image not found? → Check ECR, rebuild/push image
    ├─→ Task crashes? → Check CloudWatch logs
    └─→ IAM permissions? → Check execution role
```

## Success Criteria

Your deployment is successful when:

✅ Terraform apply completes without errors
✅ CloudFront distribution status is "Deployed"
✅ ECS shows 2 running tasks
✅ ALB target group shows 2 healthy targets
✅ Browser shows your IP address at CloudFront URL
✅ `/health` endpoint returns `{"status": "healthy"}`
✅ `/api/ip` endpoint returns JSON with your IP

**Congratulations! Your IP Viewer application is deployed! 🎉**
