# Terraform Infrastructure for IP Viewer

This directory contains the Terraform configuration for deploying the IP Viewer application on AWS using ECS Fargate, Application Load Balancer, and CloudFront.

## Architecture

The infrastructure consists of:

- **ECR Repository**: Container image registry with image scanning and lifecycle policy
- **VPC**: Custom VPC with public and private subnets across 2 availability zones
- **NAT Gateway**: Single NAT gateway for cost optimization (private subnet internet access)
- **Application Load Balancer**: ALB in public subnets with health checks
- **ECS Fargate**: Serverless container orchestration running in private subnets
- **CloudFront**: CDN distribution for global access with X-Forwarded-For header forwarding
- **Security Groups**: Least-privilege network access control

## Prerequisites

1. **AWS CLI** configured with appropriate credentials
2. **Terraform** 1.9 or later
3. **Docker** for building and pushing images
4. **AWS Account** with permissions for:
   - VPC, Subnets, Internet Gateway, NAT Gateway
   - ECR
   - ECS, IAM Roles
   - Application Load Balancer
   - CloudFront
   - CloudWatch Logs

## Deployment Steps

### 1. Initialize Terraform

```bash
cd terraform
terraform init
```

### 2. Build and Push Initial Docker Image

Before applying infrastructure, you need to create the ECR repository and push an initial image:

```bash
# Initialize Terraform to create state
terraform init

# Apply only the ECR repository first
terraform apply -target=aws_ecr_repository.this -target=aws_ecr_lifecycle_policy.this

# Get the ECR repository URL from output
ECR_URL=$(terraform output -raw ecr_repository_url)

# Login to ECR
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin $ECR_URL

# Build and tag the image
cd ../app
docker build -t ip-viewer .
docker tag ip-viewer:latest ${ECR_URL}:latest

# Push to ECR
docker push ${ECR_URL}:latest
```

### 3. Deploy Full Infrastructure

```bash
cd ../terraform
terraform plan
terraform apply
```

The deployment will take approximately 10-15 minutes.

### 4. Get CloudFront URL

After successful deployment:

```bash
terraform output cloudfront_url
```

Visit this URL to see your IP address!

## Configuration Variables

Key variables that can be customized in `variables.tf` or via `-var` flags:

| Variable | Description | Default |
|----------|-------------|---------|
| `aws_region` | AWS region | `us-east-1` |
| `app_name` | Application name | `ip-viewer` |
| `environment` | Environment name | `prod` |
| `container_image` | ECR image URI with tag | `latest` |
| `desired_count` | Number of ECS tasks | `2` |
| `task_cpu` | Fargate task CPU units | `256` |
| `task_memory` | Fargate task memory (MB) | `512` |

### Example: Custom Configuration

```bash
terraform apply \
  -var="environment=staging" \
  -var="desired_count=1" \
  -var="aws_region=us-west-2"
```

## Outputs

After deployment, the following outputs are available:

- `ecr_repository_url` - ECR repository URL for pushing images
- `cloudfront_url` - CloudFront distribution URL (application endpoint)
- `cloudfront_distribution_id` - CloudFront distribution ID (for cache invalidation)
- `alb_dns_name` - Application Load Balancer DNS name
- `ecs_cluster_name` - ECS cluster name (for CI/CD)
- `ecs_service_name` - ECS service name (for CI/CD)

## Cost Optimization Features

This infrastructure includes several cost optimizations:

1. **Single NAT Gateway**: Uses one NAT gateway instead of per-AZ (~$32/month vs ~$64/month)
2. **Minimal Fargate Resources**: 256 CPU / 512 MB memory (~$15/month for 2 tasks)
3. **CloudFront Price Class 100**: US, Canada, Europe only
4. **ECR Lifecycle Policy**: Keeps only last 5 images
5. **7-day CloudWatch Log Retention**: Reduces log storage costs

**Estimated Monthly Cost**: ~$50-70/month

## Security Features

- ECS tasks run in private subnets (no public IPs)
- Security groups restrict traffic flow (ALB → ECS only)
- Container runs as non-root user
- ECR image scanning enabled
- IAM roles for ECS tasks (no hardcoded credentials)
- ALB not directly exposed (CloudFront only recommended access)

## Updating the Application

### Manual Update

```bash
# Build and push new image
cd app
docker build -t ip-viewer .
docker tag ip-viewer:latest ${ECR_URL}:v1.0.1
docker push ${ECR_URL}:v1.0.1

# Update task definition with new image
cd ../terraform
terraform apply -var="container_image=${ECR_URL}:v1.0.1"

# Force new deployment
aws ecs update-service \
  --cluster $(terraform output -raw ecs_cluster_name) \
  --service $(terraform output -raw ecs_service_name) \
  --force-new-deployment \
  --region us-east-1
```

### CI/CD Update

Use GitHub Actions workflow (see `.github/workflows/deploy.yml`) for automated deployments.

## Cleanup

To destroy all infrastructure:

```bash
terraform destroy
```

**Warning**: This will delete all resources including the ECR repository and container images.

## Troubleshooting

### ECS Tasks Not Starting

Check CloudWatch Logs:
```bash
aws logs tail /ecs/ip-viewer-prod --follow
```

### ALB Health Check Failing

Verify the container is listening on port 8080 and responds to `/health` endpoint.

### CloudFront Not Working

- Wait 10-15 minutes for CloudFront distribution to fully deploy
- Check ALB is healthy first by accessing ALB DNS directly (not recommended for production)

### ECR Push Authentication Failed

Refresh ECR login:
```bash
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin $(terraform output -raw ecr_repository_url)
```

## File Structure

```
terraform/
├── versions.tf       # Terraform and provider versions
├── main.tf          # Provider configuration
├── variables.tf     # Input variables
├── outputs.tf       # Output values
├── ecr.tf          # ECR repository and lifecycle policy
├── vpc.tf          # VPC, subnets, NAT, security groups
├── alb.tf          # Application Load Balancer
├── ecs.tf          # ECS cluster, task definition, service
└── cloudfront.tf   # CloudFront distribution
```

## Best Practices Implemented

Based on [terraform-best-practices.com](https://www.terraform-best-practices.com/):

- ✅ Use "this" for singleton resources
- ✅ Proper resource block ordering (count/for_each → arguments → tags → depends_on → lifecycle)
- ✅ All variables have descriptions and types
- ✅ All outputs have descriptions
- ✅ Version pinning (~> 5.0 for AWS provider)
- ✅ Separate files for logical resource groups
- ✅ Default tags using provider default_tags
- ✅ Meaningful resource naming with context

## Next Steps

1. Set up GitHub Actions CI/CD pipeline (see Phase 4 in plan.md)
2. Configure custom domain name with ACM certificate
3. Add WAF rules to CloudFront for additional security
4. Set up CloudWatch alarms for monitoring
5. Consider Fargate Spot for non-production environments (50% cost savings)
