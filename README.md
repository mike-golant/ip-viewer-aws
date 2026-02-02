# IP Viewer Application

A production-ready web application that displays a user's IP address, deployed on AWS using ECS Fargate with CloudFront CDN and automated CI/CD via GitHub Actions.

## Architecture Overview

```
User Request
     │
     ▼
┌─────────────────┐
│   CloudFront    │  ◄── CDN, SSL/TLS, X-Forwarded-For
│  (Global CDN)   │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│  Application    │  ◄── Load balancing, health checks
│  Load Balancer  │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│   ECS Fargate   │  ◄── Container runtime (private subnet)
│   (2+ Tasks)    │
└────────┬────────┘
         │
         ▼
┌─────────────────┐
│  Docker Image   │  ◄── Python Flask app
│   from ECR      │
└─────────────────┘
```

## Features

### Application (Phase 2)
- ✅ Python Flask web server
- ✅ Extracts client IP from `X-Forwarded-For` header
- ✅ Health check endpoint (`/health`)
- ✅ Multi-stage Dockerfile for optimized image size
- ✅ Runs as non-root user for security
- ✅ Comprehensive error handling

### Infrastructure (Phase 3)
- ✅ **VPC**: Custom VPC with public/private subnets across 2 AZs
- ✅ **ECR**: Container registry with image scanning and lifecycle policy
- ✅ **ECS Fargate**: Serverless container orchestration
- ✅ **Application Load Balancer**: Traffic distribution and health checks
- ✅ **CloudFront**: Global CDN with custom caching
- ✅ **Security**: Security groups, NAT Gateway, no public IPs on tasks
- ✅ **Monitoring**: CloudWatch logs and metrics

### CI/CD Pipeline (Phase 4)
- ✅ Automated deployment on push to `main`
- ✅ Docker image build and push to ECR
- ✅ ECS rolling deployment with health checks
- ✅ CloudFront cache invalidation
- ✅ OIDC authentication (no long-lived credentials)
- ✅ Deployment status reporting

## Project Structure

```
interw/
├── app/                          # Application code
│   ├── app.py                    # Flask application
│   ├── Dockerfile                # Multi-stage Docker build
│   ├── requirements.txt          # Python dependencies
│   ├── .dockerignore            # Docker build exclusions
│   └── README.md                 # App documentation
│
├── terraform/                    # Infrastructure as Code
│   ├── main.tf                   # Provider and backend config
│   ├── variables.tf              # Input variables
│   ├── outputs.tf                # Output values
│   ├── versions.tf               # Provider version constraints
│   ├── ecr.tf                    # ECR repository
│   ├── vpc.tf                    # VPC and networking
│   ├── ecs.tf                    # ECS cluster and service
│   ├── alb.tf                    # Application Load Balancer
│   ├── cloudfront.tf             # CloudFront distribution
│   ├── terraform.tfvars.example  # Example configuration
│   ├── .gitignore               # Terraform exclusions
│   ├── README.md                 # Terraform documentation
│   ├── DEPLOYMENT_GUIDE.md       # Step-by-step deployment
│   ├── ARCHITECTURE.md           # Architecture details
│   └── QUICK_REFERENCE.md        # Quick command reference
│
├── .github/                      # GitHub Actions CI/CD
│   ├── workflows/
│   │   └── deploy.yml           # Deployment workflow
│   ├── scripts/
│   │   ├── get-github-secrets.sh # Extract Terraform outputs
│   │   └── setup-oidc.sh        # Automated OIDC setup
│   ├── iam/
│   │   ├── github-actions-policy.json     # IAM permissions
│   │   └── oidc-trust-policy.json        # OIDC trust policy
│   ├── CICD_SETUP.md            # CI/CD setup guide
│   └── README.md                 # CI/CD quick reference
│
├── plan.md                       # Implementation plan
├── PHASE3_COMPLETE.md           # Phase 3 completion summary
├── PHASE4_COMPLETE.md           # Phase 4 completion summary
└── README.md                     # This file
```

## Quick Start

### Prerequisites

- AWS Account with appropriate permissions
- AWS CLI installed and configured
- Terraform >= 1.0
- Docker installed
- Git and GitHub account (for CI/CD)

### 1. Deploy Infrastructure

```bash
# Clone the repository
git clone <your-repo-url>
cd interw

# Initialize and deploy infrastructure
cd terraform
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your values
terraform init
terraform plan
terraform apply
```

### 2. Build and Push Initial Image

```bash
# Get ECR repository URL from Terraform output
ECR_URL=$(cd terraform && terraform output -raw ecr_repository_url)
AWS_REGION=$(cd terraform && terraform output -raw aws_region || echo "us-east-1")

# Login to ECR
aws ecr get-login-password --region $AWS_REGION | \
  docker login --username AWS --password-stdin $ECR_URL

# Build and push image
cd app
docker build -t ip-viewer .
docker tag ip-viewer:latest $ECR_URL:latest
docker push $ECR_URL:latest
```

### 3. Setup CI/CD (Optional but Recommended)

```bash
# Automated OIDC setup
cd .github/scripts
./setup-oidc.sh <your-github-org> <your-repo-name> us-east-1

# Get GitHub secrets configuration
./get-github-secrets.sh ../../terraform
# Add the displayed secrets to your GitHub repository
```

### 4. Access the Application

```bash
# Get CloudFront URL
cd terraform
terraform output cloudfront_url
```

Visit the URL in your browser to see your IP address!

## Detailed Guides

- **[Application Documentation](app/README.md)** - How the Flask app works
- **[Terraform Documentation](terraform/README.md)** - Infrastructure overview
- **[Deployment Guide](terraform/DEPLOYMENT_GUIDE.md)** - Step-by-step deployment
- **[CI/CD Setup](/.github/CICD_SETUP.md)** - GitHub Actions configuration
- **[Architecture Details](terraform/ARCHITECTURE.md)** - Deep dive into design

## Common Operations

### View Application Logs

```bash
# Get cluster and service names
cd terraform
CLUSTER=$(terraform output -raw ecs_cluster_name)
SERVICE=$(terraform output -raw ecs_service_name)

# View logs
aws logs tail /ecs/$CLUSTER --follow
```

### Update Application

```bash
# Make changes to app/app.py
# Commit and push to main (triggers CI/CD)
git add .
git commit -m "Update application"
git push origin main

# Or manually build and deploy
cd app
docker build -t ip-viewer .
docker tag ip-viewer:latest $ECR_URL:$(git rev-parse --short HEAD)
docker push $ECR_URL:$(git rev-parse --short HEAD)

# Update ECS service (triggers new deployment)
aws ecs update-service \
  --cluster $CLUSTER \
  --service $SERVICE \
  --force-new-deployment
```

### Rollback Deployment

```bash
# List recent task definitions
aws ecs list-task-definitions \
  --family-prefix ip-viewer \
  --sort DESC \
  --max-items 5

# Rollback to previous version
aws ecs update-service \
  --cluster $CLUSTER \
  --service $SERVICE \
  --task-definition ip-viewer-prod:PREVIOUS_VERSION
```

### Destroy Infrastructure

```bash
# Warning: This will destroy all resources!
cd terraform
terraform destroy
```

## Architecture Details

### Networking

- **VPC**: 10.0.0.0/16
- **Public Subnets**: 10.0.1.0/24, 10.0.2.0/24 (ALB)
- **Private Subnets**: 10.0.11.0/24, 10.0.12.0/24 (ECS tasks)
- **Availability Zones**: 2 (high availability)
- **NAT Gateway**: Single NAT for cost optimization

### Security

- ✅ ECS tasks in private subnets (no direct internet access)
- ✅ Security groups restrict traffic flow
- ✅ Container runs as non-root user
- ✅ ECR image scanning enabled
- ✅ CloudWatch logs for audit trail
- ✅ No hardcoded credentials
- ✅ HTTPS via CloudFront (recommended to enable)

### Scalability

- **ECS Service**: Auto-scaling based on CPU/memory (configurable)
- **ALB**: Automatically handles traffic spikes
- **CloudFront**: Global CDN with edge caching
- **Fargate**: Serverless, scales automatically

### Cost Optimization

- ✅ Minimal Fargate task size (256 CPU / 512 MB)
- ✅ Single NAT Gateway (not per-AZ)
- ✅ CloudFront price class: US, Canada, Europe only
- ✅ ECR lifecycle policy (keeps last 5 images)
- ✅ Consider Fargate Spot for non-production

**Estimated Cost**: ~$30-50/month for minimal traffic

## Monitoring and Observability

### CloudWatch Logs

```bash
# View application logs
aws logs tail /ecs/ip-viewer-prod --follow

# Filter for errors
aws logs tail /ecs/ip-viewer-prod --follow --filter-pattern "ERROR"
```

### ECS Service Metrics

```bash
# Check service health
aws ecs describe-services \
  --cluster ip-viewer-prod \
  --services ip-viewer-prod
```

### CloudFront Metrics

- Access CloudFront console
- View requests, error rates, cache hit ratio
- Set up alarms for 4xx/5xx errors

## Troubleshooting

### Application returns 502/503

1. Check ECS task logs in CloudWatch
2. Verify tasks are healthy in target group
3. Check security group allows ALB → ECS traffic
4. Verify health check endpoint (`/health`) works

### Cannot access CloudFront URL

1. Verify distribution is deployed (not "In Progress")
2. Check ALB is healthy
3. Verify origin is set to ALB DNS name
4. Check CloudFront origin protocol settings

### CI/CD pipeline fails

1. Check GitHub Actions logs for errors
2. Verify all GitHub secrets are set correctly
3. Confirm IAM permissions are complete
4. See [CI/CD Troubleshooting](.github/CICD_SETUP.md#troubleshooting)

### High AWS costs

1. Check ECS task count (should be 2 for dev)
2. Verify old ECR images are cleaned up
3. Consider single NAT Gateway
4. Review CloudWatch logs retention
5. Use Fargate Spot for non-production

## Security Best Practices

- [ ] Enable HTTPS on CloudFront with ACM certificate
- [ ] Enable AWS WAF on CloudFront (if needed)
- [ ] Set up AWS Config for compliance
- [ ] Enable VPC Flow Logs for network monitoring
- [ ] Use AWS Secrets Manager for sensitive values
- [ ] Enable container insights for ECS
- [ ] Set up AWS Security Hub
- [ ] Regular security audits with AWS Trusted Advisor

## Development Workflow

### Local Development

```bash
cd app

# Run locally
python app.py
# Visit http://localhost:8080

# Or with Docker
docker build -t ip-viewer .
docker run -p 8080:8080 ip-viewer
```

### Testing

```bash
# Test health endpoint
curl http://localhost:8080/health

# Test IP detection
curl http://localhost:8080

# Test with custom header
curl -H "X-Forwarded-For: 1.2.3.4, 5.6.7.8" http://localhost:8080
```

### Making Changes

1. Create feature branch
2. Make changes to code
3. Test locally
4. Commit and push
5. Create pull request
6. After review, merge to `main`
7. CI/CD automatically deploys

## Contributing

This is an interview project, but if you'd like to suggest improvements:

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test thoroughly
5. Submit a pull request

## License

This project is created for educational and interview purposes.

## Support

For issues or questions:
- Check the documentation in each directory
- Review troubleshooting sections
- Check AWS CloudWatch logs
- Verify configuration settings

## Acknowledgments

Built following AWS Well-Architected Framework best practices:
- ✅ Operational Excellence: Infrastructure as Code, CI/CD automation
- ✅ Security: Defense in depth, least privilege
- ✅ Reliability: Multi-AZ deployment, health checks
- ✅ Performance Efficiency: CloudFront CDN, optimized container images
- ✅ Cost Optimization: Right-sizing, lifecycle policies
- ✅ Sustainability: Minimal resource usage, serverless where possible

---

**Status**: ✅ All Phases Complete (Phases 1-4)

For phase-specific details:
- [Phase 3 Summary](PHASE3_COMPLETE.md)
- [Phase 4 Summary](PHASE4_COMPLETE.md)
