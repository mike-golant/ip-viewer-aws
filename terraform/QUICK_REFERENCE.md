# Terraform Quick Reference Card

## Essential Commands

### Initial Setup
```bash
terraform init              # Initialize Terraform
terraform fmt               # Format code
terraform validate          # Validate syntax
```

### Deployment
```bash
terraform plan              # Preview changes
terraform apply             # Deploy infrastructure
terraform apply -auto-approve  # Deploy without confirmation
```

### Outputs
```bash
terraform output                    # Show all outputs
terraform output ecr_repository_url # Show specific output
terraform output -raw cloudfront_url # Raw output (no quotes)
terraform output -json              # JSON format
```

### Updates
```bash
terraform plan              # Preview changes
terraform apply             # Apply changes
terraform apply -var="desired_count=3"  # Override variable
```

### Cleanup
```bash
terraform destroy           # Destroy all resources
terraform destroy -auto-approve  # Destroy without confirmation
```

### State Management
```bash
terraform show              # Show current state
terraform state list        # List all resources
terraform state show aws_ecs_cluster.this  # Show resource details
```

## One-Liners

### Deploy from scratch
```bash
cd terraform && \
terraform init && \
terraform apply -target=aws_ecr_repository.this -target=aws_ecr_lifecycle_policy.this -auto-approve && \
cd ../app && \
ECR_URL=$(cd ../terraform && terraform output -raw ecr_repository_url) && \
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin $ECR_URL && \
docker build -t ip-viewer . && \
docker tag ip-viewer:latest ${ECR_URL}:latest && \
docker push ${ECR_URL}:latest && \
cd ../terraform && \
terraform apply -auto-approve
```

### Get CloudFront URL
```bash
cd terraform && terraform output -raw cloudfront_url
```

### Update application (new image)
```bash
cd app && \
docker build -t ip-viewer . && \
ECR_URL=$(cd ../terraform && terraform output -raw ecr_repository_url) && \
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin $ECR_URL && \
docker tag ip-viewer:latest ${ECR_URL}:latest && \
docker push ${ECR_URL}:latest && \
cd ../terraform && \
aws ecs update-service \
  --cluster $(terraform output -raw ecs_cluster_name) \
  --service $(terraform output -raw ecs_service_name) \
  --force-new-deployment \
  --region us-east-1
```

### Check ECS service status
```bash
aws ecs describe-services \
  --cluster $(cd terraform && terraform output -raw ecs_cluster_name) \
  --services $(cd terraform && terraform output -raw ecs_service_name) \
  --region us-east-1 \
  --query 'services[0].{Status:status,Running:runningCount,Desired:desiredCount}'
```

### Tail ECS logs
```bash
aws logs tail /ecs/ip-viewer-prod --follow --region us-east-1
```

### Check ALB targets
```bash
aws elbv2 describe-target-health \
  --target-group-arn $(aws elbv2 describe-target-groups \
    --names ip-viewer-prod \
    --region us-east-1 \
    --query 'TargetGroups[0].TargetGroupArn' \
    --output text) \
  --region us-east-1
```

### CloudFront cache invalidation
```bash
aws cloudfront create-invalidation \
  --distribution-id $(cd terraform && terraform output -raw cloudfront_distribution_id) \
  --paths "/*"
```

## Variables Override Examples

### Different environment
```bash
terraform apply -var="environment=staging"
```

### Different region
```bash
terraform apply -var="aws_region=us-west-2" -var="availability_zones=[\"us-west-2a\",\"us-west-2b\"]"
```

### Different task count
```bash
terraform apply -var="desired_count=3"
```

### Different task size
```bash
terraform apply -var="task_cpu=512" -var="task_memory=1024"
```

### Different image
```bash
terraform apply -var="container_image=123456789012.dkr.ecr.us-east-1.amazonaws.com/ip-viewer-prod:v1.0.1"
```

### Multiple variables
```bash
terraform apply \
  -var="environment=staging" \
  -var="desired_count=1" \
  -var="task_cpu=256"
```

## Common Scenarios

### Scenario: First deployment
```bash
# 1. Initialize
terraform init

# 2. Create ECR
terraform apply -target=aws_ecr_repository.this -target=aws_ecr_lifecycle_policy.this

# 3. Build and push image
ECR_URL=$(terraform output -raw ecr_repository_url)
cd ../app
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin $ECR_URL
docker build -t ip-viewer .
docker tag ip-viewer:latest ${ECR_URL}:latest
docker push ${ECR_URL}:latest

# 4. Deploy everything
cd ../terraform
terraform apply
```

### Scenario: Update application code
```bash
# 1. Make changes to app
cd app
# Edit app.py

# 2. Build and push
docker build -t ip-viewer .
ECR_URL=$(cd ../terraform && terraform output -raw ecr_repository_url)
aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin $ECR_URL
docker tag ip-viewer:latest ${ECR_URL}:latest
docker push ${ECR_URL}:latest

# 3. Force new deployment
aws ecs update-service \
  --cluster $(cd ../terraform && terraform output -raw ecs_cluster_name) \
  --service $(cd ../terraform && terraform output -raw ecs_service_name) \
  --force-new-deployment \
  --region us-east-1
```

### Scenario: Scale up/down
```bash
# Scale up to 5 tasks
terraform apply -var="desired_count=5"

# Scale down to 1 task
terraform apply -var="desired_count=1"
```

### Scenario: Change to larger tasks
```bash
terraform apply -var="task_cpu=512" -var="task_memory=1024"
```

### Scenario: View logs
```bash
# Tail logs
aws logs tail /ecs/ip-viewer-prod --follow

# Last 100 lines
aws logs tail /ecs/ip-viewer-prod --since 1h

# Search for errors
aws logs filter-log-events \
  --log-group-name /ecs/ip-viewer-prod \
  --filter-pattern "ERROR"
```

### Scenario: Troubleshoot unhealthy targets
```bash
# 1. Check ECS service
aws ecs describe-services \
  --cluster $(terraform output -raw ecs_cluster_name) \
  --services $(terraform output -raw ecs_service_name) \
  --region us-east-1

# 2. Check task status
aws ecs list-tasks \
  --cluster $(terraform output -raw ecs_cluster_name) \
  --region us-east-1

# 3. Check logs
aws logs tail /ecs/ip-viewer-prod --follow

# 4. Check target health
aws elbv2 describe-target-health \
  --target-group-arn $(aws elbv2 describe-target-groups --names ip-viewer-prod --query 'TargetGroups[0].TargetGroupArn' --output text)
```

### Scenario: Complete teardown
```bash
terraform destroy
```

### Scenario: Teardown but keep ECR
```bash
# Remove ECR from state
terraform state rm aws_ecr_repository.this
terraform state rm aws_ecr_lifecycle_policy.this

# Destroy everything else
terraform destroy
```

## Useful Outputs

```bash
# All outputs
terraform output

# Specific outputs
terraform output ecr_repository_url
terraform output cloudfront_url
terraform output cloudfront_distribution_id
terraform output alb_dns_name
terraform output ecs_cluster_name
terraform output ecs_service_name
terraform output vpc_id
```

## Debugging

### Terraform debug
```bash
TF_LOG=DEBUG terraform apply  # Verbose logging
TF_LOG=TRACE terraform apply  # Very verbose logging
```

### AWS debug
```bash
aws ecs describe-services --cluster NAME --services NAME --region us-east-1 --debug
```

### Common error: State locked
```bash
# See who has the lock
terraform force-unlock <LOCK_ID>
```

### Common error: ECR authentication expired
```bash
# Re-authenticate
aws ecr get-login-password --region us-east-1 | \
  docker login --username AWS --password-stdin $(terraform output -raw ecr_repository_url)
```

## Testing

### Test CloudFront URL
```bash
curl -v $(terraform output -raw cloudfront_url)
```

### Test health endpoint
```bash
curl $(terraform output -raw cloudfront_url)/health
```

### Test API endpoint
```bash
curl $(terraform output -raw cloudfront_url)/api/ip
```

### Test ALB directly (not recommended for production)
```bash
curl http://$(terraform output -raw alb_dns_name)
```

## Cost Management

### Estimate costs
```bash
# Use Infracost (if installed)
infracost breakdown --path .

# Or check AWS Cost Explorer
aws ce get-cost-and-usage \
  --time-period Start=2026-02-01,End=2026-02-28 \
  --granularity MONTHLY \
  --metrics UnblendedCost
```

### Reduce costs for dev/staging
```bash
# Single task
terraform apply -var="desired_count=1"

# Or destroy when not in use
terraform destroy
```

## Environment-specific deployments

### Development
```bash
terraform workspace new dev
terraform apply \
  -var="environment=dev" \
  -var="desired_count=1"
```

### Staging
```bash
terraform workspace new staging
terraform apply \
  -var="environment=staging" \
  -var="desired_count=2"
```

### Production
```bash
terraform workspace new prod
terraform apply \
  -var="environment=prod" \
  -var="desired_count=3"
```

## Backup & Restore

### Backup state
```bash
cp terraform.tfstate terraform.tfstate.backup
```

### Export outputs to file
```bash
terraform output -json > outputs.json
```

## Security

### Scan for security issues
```bash
# Trivy
trivy config .

# Checkov
checkov -d .

# tfsec (if installed)
tfsec .
```

### Check for secrets
```bash
# TruffleHog (if installed)
trufflehog filesystem .

# Or use grep
grep -r "AKIA" .  # AWS access keys
grep -r "password\s*=" .
```

## Monitoring

### CloudWatch metrics
```bash
# ECS CPU utilization
aws cloudwatch get-metric-statistics \
  --namespace AWS/ECS \
  --metric-name CPUUtilization \
  --dimensions Name=ClusterName,Value=$(terraform output -raw ecs_cluster_name) Name=ServiceName,Value=$(terraform output -raw ecs_service_name) \
  --start-time $(date -u -d '1 hour ago' +%Y-%m-%dT%H:%M:%S) \
  --end-time $(date -u +%Y-%m-%dT%H:%M:%S) \
  --period 300 \
  --statistics Average \
  --region us-east-1
```

### ALB requests
```bash
aws cloudwatch get-metric-statistics \
  --namespace AWS/ApplicationELB \
  --metric-name RequestCount \
  --dimensions Name=LoadBalancer,Value=$(aws elbv2 describe-load-balancers --names ip-viewer-prod --query 'LoadBalancers[0].LoadBalancerArn' --output text | cut -d: -f6) \
  --start-time $(date -u -d '1 hour ago' +%Y-%m-%dT%H:%M:%S) \
  --end-time $(date -u +%Y-%m-%dT%H:%M:%S) \
  --period 300 \
  --statistics Sum \
  --region us-east-1
```

## Keyboard Shortcuts (when in terraform directory)

```bash
# Set up aliases in ~/.bashrc or ~/.zshrc
alias tf='terraform'
alias tfi='terraform init'
alias tfp='terraform plan'
alias tfa='terraform apply'
alias tfd='terraform destroy'
alias tfo='terraform output'
alias tfs='terraform show'
alias tfv='terraform validate'
alias tff='terraform fmt'

# Then you can use:
tf init
tfp
tfa
```

## Pro Tips

1. **Always run `terraform plan` before `terraform apply`**
2. **Keep state files secure** (use S3 backend with encryption)
3. **Use workspaces** for multiple environments
4. **Pin versions** in versions.tf (already done)
5. **Tag everything** (already done via default_tags)
6. **Use variables** for customization (already configured)
7. **Document changes** in commit messages
8. **Test in dev/staging** before production
9. **Monitor costs** regularly
10. **Back up state files** before major changes

## Resources

- [Terraform AWS Provider Docs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [AWS ECS Documentation](https://docs.aws.amazon.com/ecs/)
- [AWS CLI Reference](https://awscli.amazonaws.com/v2/documentation/api/latest/index.html)
- [Terraform Best Practices](https://www.terraform-best-practices.com/)
