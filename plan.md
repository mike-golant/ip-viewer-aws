Implementation Plan
Phase 1: Project Structure Setup
interw/├── app/│   ├── app.py (or index.js, main.go)│   ├── Dockerfile│   └── requirements.txt (or package.json)├── terraform/│   ├── main.tf│   ├── variables.tf│   ├── outputs.tf│   ├── versions.tf│   ├── ecr.tf│   ├── vpc.tf│   ├── ecs.tf│   ├── alb.tf│   └── cloudfront.tf├── .github/│   └── workflows/│       └── deploy.yml└── README.md
Phase 2: Application Development
Web Application Components:
Language Choice - Recommend Python Flask or Node.js Express (simple and quick)
IP Detection Logic:
Check X-Forwarded-For header (from CloudFront/ALB)
Extract first comma-separated value (original client IP)
Fallback to remote address if header missing
Dockerfile:
Use official base image (python:3.11-slim or node:18-alpine)
Expose port 80 or 8080
Non-root user for security
Multi-stage build for smaller image size
Phase 3: Terraform Infrastructure
Resource Organization (following Terraform best practices):
1. ECR Repository (ecr.tf):
Single ECR repository for app images
Image scanning enabled
Lifecycle policy to keep last 5 images
2. VPC & Networking (vpc.tf):
New VPC with CIDR block
2 public subnets (for ALB) across 2 AZs
2 private subnets (for ECS tasks) across 2 AZs
Internet Gateway for public subnets
NAT Gateway for private subnets (for ECR image pulls)
Security groups:
ALB SG: Allow 80/443 from CloudFront
ECS SG: Allow traffic from ALB only
3. ECS Cluster & Service (ecs.tf):
ECS cluster (Fargate)
Task definition:
Container definition referencing ECR image
CPU: 256 (.25 vCPU)
Memory: 512 MB
Port mapping: container port → target group
CloudWatch logs enabled
Task execution role with ECR pull permissions
ECS service:
Desired count: 2 tasks
Launch type: FARGATE
Network configuration in private subnets
Load balancer attachment to target group
Health check grace period
4. Application Load Balancer (alb.tf):
ALB in public subnets
Target group:
Target type: IP
Health check path: /
Health check interval: 30s
Listener on port 80 forwarding to target group
Security group allowing traffic from CloudFront
5. CloudFront Distribution (cloudfront.tf):
Origin: ALB DNS name
Origin protocol: HTTP only
Cache behavior:
Forward X-Forwarded-For header
TTL settings (minimal for IP display)
Price class: Use Only US, Canada, Europe (cost optimization)
Cache invalidation path: / (from CI/CD)
6. Variables (variables.tf):
variable "aws_region" {  description = "AWS region for resources"  type        = string  default     = "us-east-1"}variable "app_name" {  description = "Application name for resource naming"  type        = string  default     = "ip-viewer"}variable "environment" {  description = "Environment name"  type        = string  default     = "prod"}variable "container_image" {  description = "ECR image URI with tag"  type        = string  default     = "latest"  # Will be overridden by CI/CD}
7. Outputs (outputs.tf):
output "ecr_repository_url" {  description = "ECR repository URL for pushing images"  value       = aws_ecr_repository.app.repository_url}output "cloudfront_url" {  description = "CloudFront distribution URL"  value       = aws_cloudfront_distribution.app.domain_name}output "cloudfront_distribution_id" {  description = "CloudFront distribution ID for cache invalidation"  value       = aws_cloudfront_distribution.app.id}output "ecs_cluster_name" {  description = "ECS cluster name"  value       = aws_ecs_cluster.app.name}output "ecs_service_name" {  description = "ECS service name"  value       = aws_ecs_service.app.name}
Phase 4: GitHub Actions CI/CD Pipeline
Workflow Stages (.github/workflows/deploy.yml):
Trigger: Push to main branch
Build Stage:
Checkout code
Configure AWS credentials using aws-actions/configure-aws-credentials@v4
Login to ECR using aws-actions/amazon-ecr-login@v2
Build Docker image with tag (commit SHA)
Push image to ECR
Deploy Stage:
Update ECS task definition with new image
Update ECS service to use new task definition
Wait for deployment to stabilize
Invalidate Cache:
CloudFront cache invalidation for path /
Required GitHub Secrets:
AWS_REGION                    # e.g., us-east-1AWS_ACCOUNT_ID                # 12-digit account IDECR_REPOSITORY                # Repository nameECS_CLUSTER_NAME              # From Terraform outputECS_SERVICE_NAME              # From Terraform outputCLOUDFRONT_DISTRIBUTION_ID    # From Terraform output
AWS Credentials Options:
OIDC provider (recommended - no long-lived credentials)
IAM user with access keys (simpler for interview)
Required IAM Permissions:
ECR: Push images
ECS: Update task definition and service
CloudFront: Create invalidation
IAM: Pass role to ECS tasks
Phase 5: Deployment Steps
Initial Infrastructure Setup:
Initialize Terraform:
   cd terraform   terraform init
Build and Push Initial Image Manually:
   cd app   aws ecr get-login-password | docker login --username AWS --password-stdin <ecr-url>   docker build -t ip-viewer .   docker tag ip-viewer:latest <ecr-url>:latest   docker push <ecr-url>:latest
Deploy Infrastructure:
   cd terraform   terraform plan   terraform apply
Configure GitHub Secrets:
Extract outputs from Terraform
Add to GitHub repository secrets
Test CI/CD:
Make code change
Push to main
Verify automatic deployment
Phase 6: Verification & Testing
Health Checks:
ECS task health in target group
ALB target health check status
CloudFront distribution status
Functional Testing:
Access CloudFront URL from browser
Verify IP address displayed matches your public IP
Test from different locations/IPs
Curl test: curl https://<cloudfront-domain>
CI/CD Testing:
Make small app change
Push to main
Monitor GitHub Actions workflow
Verify new version deployed
Check CloudFront cache invalidated
Key Considerations
Security Best Practices:
Don't expose ALB directly (CloudFront only)
Use security groups to restrict traffic flow
Enable ECS task IAM roles (not hardcoded credentials)
Container runs as non-root user
No public IP on ECS tasks
Cost Optimization:
Use Fargate Spot for non-production (50% savings)
Minimal Fargate task sizing (256 CPU / 512 MB)
Single NAT Gateway (not per-AZ)
CloudFront price class restriction
ECR lifecycle policy to clean old images
Terraform Best Practices (from skill):
Use count = var.create_resource ? 1 : 0 for conditional resources
Resource naming: Use "this" for singleton resources
Order in resource blocks: count/for_each → arguments → tags → depends_on → lifecycle
All variables have descriptions and types
All outputs have descriptions
Version pinning: ~> 5.0 for AWS provider
Header Forwarding:
CloudFront must forward X-Forwarded-For header
ALB appends to X-Forwarded-For header
App extracts first IP from comma-separated list
Estimated Timeline
App Development: 30-60 minutes
Terraform Infrastructure: 2-3 hours
GitHub Actions Setup: 1 hour
Testing & Debugging: 1-2 hours
Documentation: 30 minutes
Total: 5-7 hours