# Infrastructure Architecture

## Overview

This infrastructure deploys a containerized IP viewer application on AWS using modern best practices for security, scalability, and cost optimization.

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│                         Internet Users                              │
└────────────────────────────┬────────────────────────────────────────┘
                             │
                             │ HTTPS
                             ▼
                    ┌────────────────────┐
                    │   CloudFront CDN   │
                    │  (Global Edge)     │
                    │ - Caching (60s)    │
                    │ - X-Forwarded-For  │
                    └─────────┬──────────┘
                              │
                              │ HTTP
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│                            VPC (10.0.0.0/16)                        │
│                                                                     │
│  ┌────────────────────────────────────────────────────────────────┐ │
│  │                    Public Subnets                              │ │
│  │                                                                │ │
│  │  ┌──────────────┐              ┌──────────────┐              │ │
│  │  │     ALB      │              │     NAT      │              │ │
│  │  │ (Multi-AZ)   │              │   Gateway    │              │ │
│  │  │ - Port 80    │              │              │              │ │
│  │  │ - Health /   │              │              │              │ │
│  │  └──────┬───────┘              └──────────────┘              │ │
│  └─────────┼────────────────────────────────────────────────────┘ │
│            │                                                       │
│  ┌─────────▼──────────────────────────────────────────────────┐   │
│  │                   Private Subnets                          │   │
│  │                                                            │   │
│  │  ┌──────────────┐              ┌──────────────┐          │   │
│  │  │  ECS Fargate │              │  ECS Fargate │          │   │
│  │  │   Task 1     │              │   Task 2     │          │   │
│  │  │ (us-east-1a) │              │ (us-east-1b) │          │   │
│  │  │ - Port 8080  │              │ - Port 8080  │          │   │
│  │  │ - No Public  │              │ - No Public  │          │   │
│  │  │   IP         │              │   IP         │          │   │
│  │  └──────┬───────┘              └──────┬───────┘          │   │
│  │         │                              │                  │   │
│  │         └──────────────┬───────────────┘                  │   │
│  │                        │                                  │   │
│  │                        │ Pull Images                      │   │
│  └────────────────────────┼──────────────────────────────────┘   │
└───────────────────────────┼──────────────────────────────────────┘
                            │
                            ▼
                   ┌────────────────┐
                   │  ECR Registry  │
                   │ - IP Viewer    │
                   │ - Scan Images  │
                   │ - Keep Last 5  │
                   └────────────────┘
```

## Traffic Flow

### User Request Flow

1. **User** → CloudFront (HTTPS)
2. **CloudFront** → ALB (HTTP, forwards X-Forwarded-For header)
3. **ALB** → ECS Task (HTTP on port 8080, appends to X-Forwarded-For)
4. **ECS Task** → Extracts first IP from X-Forwarded-For header
5. **Response** → User sees their original IP address

### IP Address Detection

```
Client IP: 203.0.113.45
    ↓
CloudFront adds: X-Forwarded-For: 203.0.113.45
    ↓
ALB appends: X-Forwarded-For: 203.0.113.45, 192.0.2.10
    ↓
App extracts: 203.0.113.45 (first IP)
    ↓
Display to user: "Your IP: 203.0.113.45"
```

## Component Details

### 1. ECR (Elastic Container Registry)

- **Purpose**: Store Docker images
- **Features**:
  - Image scanning on push (security)
  - Lifecycle policy (keep last 5 images)
  - Private repository
- **Cost**: ~$0.10/GB/month (storage)

### 2. VPC (Virtual Private Cloud)

- **CIDR**: 10.0.0.0/16
- **Subnets**:
  - Public (10.0.0.0/24, 10.0.1.0/24) - for ALB
  - Private (10.0.100.0/24, 10.0.101.0/24) - for ECS tasks
- **Availability Zones**: 2 (us-east-1a, us-east-1b)
- **Internet Access**:
  - Public: Internet Gateway
  - Private: NAT Gateway (in one AZ for cost optimization)

### 3. Security Groups

#### ALB Security Group
- **Inbound**:
  - Port 80 from 0.0.0.0/0 (HTTP)
  - Port 443 from 0.0.0.0/0 (HTTPS - future)
- **Outbound**: All

#### ECS Tasks Security Group
- **Inbound**:
  - Port 8080 from ALB Security Group only
- **Outbound**: All (for ECR image pulls, CloudWatch logs)

### 4. Application Load Balancer

- **Type**: Application Load Balancer (Layer 7)
- **Scheme**: Internet-facing
- **Subnets**: Public subnets in 2 AZs
- **Target Group**:
  - Type: IP (required for Fargate)
  - Protocol: HTTP
  - Port: 8080
  - Health Check: /health every 30s
- **Listener**: Port 80 → Forward to target group

### 5. ECS Fargate

#### Cluster
- **Name**: ip-viewer-prod
- **Features**: Container Insights enabled

#### Task Definition
- **Launch Type**: Fargate
- **CPU**: 256 units (0.25 vCPU)
- **Memory**: 512 MB
- **Networking**: awsvpc mode
- **Container**:
  - Image: From ECR
  - Port: 8080
  - Logging: CloudWatch Logs (/ecs/ip-viewer-prod)

#### Service
- **Desired Count**: 2 tasks
- **Placement**: Private subnets across 2 AZs
- **Load Balancing**: Connected to ALB target group
- **Health Check Grace**: 60 seconds

#### IAM Roles
- **Task Execution Role**: Pull images, write logs
- **Task Role**: Application permissions (currently none needed)

### 6. CloudFront

- **Purpose**: Global CDN, SSL termination, caching
- **Origin**: ALB DNS name
- **Protocol**: HTTP to origin (ALB handles SSL termination in future)
- **Caching**:
  - Default TTL: 60 seconds (minimal caching for IP display)
  - Min TTL: 0 seconds
  - Max TTL: 300 seconds
- **Headers**: Forward X-Forwarded-For to origin
- **Price Class**: 100 (US, Canada, Europe only)
- **Cost**: ~$1-5/month (depending on traffic)

### 7. CloudWatch Logs

- **Log Group**: /ecs/ip-viewer-prod
- **Retention**: 7 days
- **Purpose**: Container logs, debugging

## Security Architecture

### Network Security

```
┌─────────────────────────────────────────────┐
│ Defense in Depth Layers                     │
├─────────────────────────────────────────────┤
│ 1. CloudFront (Edge Protection)             │
│    - DDoS protection via AWS Shield         │
│    - Geographic restrictions (optional)     │
├─────────────────────────────────────────────┤
│ 2. Public Subnet (ALB)                      │
│    - Security Group: 80/443 from Internet   │
│    - No direct access to ECS                │
├─────────────────────────────────────────────┤
│ 3. Private Subnet (ECS)                     │
│    - Security Group: 8080 from ALB only     │
│    - No public IP addresses                 │
│    - Internet via NAT Gateway               │
├─────────────────────────────────────────────┤
│ 4. Container Security                       │
│    - Non-root user                          │
│    - ECR image scanning                     │
│    - IAM roles (no credentials in code)     │
└─────────────────────────────────────────────┘
```

### IAM Security

- **Task Execution Role**:
  - Pull images from ECR
  - Write logs to CloudWatch
  - Managed policy: AmazonECSTaskExecutionRolePolicy

- **Task Role**:
  - Application-level permissions
  - Currently minimal (app doesn't access AWS services)

### Best Practices Applied

✅ **Principle of Least Privilege**: Minimal IAM permissions
✅ **Defense in Depth**: Multiple security layers
✅ **No Hardcoded Credentials**: IAM roles for everything
✅ **Private Resources**: ECS tasks not publicly accessible
✅ **Image Scanning**: ECR scans for vulnerabilities
✅ **Container Security**: Non-root user in Dockerfile

## Cost Breakdown

### Monthly Estimates (US East 1)

| Service | Resource | Cost |
|---------|----------|------|
| **ECS Fargate** | 2 tasks × 0.25 vCPU × 0.5 GB × 730 hours | ~$15 |
| **NAT Gateway** | 1 NAT × 730 hours + data transfer | ~$35 |
| **ALB** | 1 ALB × 730 hours + LCU | ~$20 |
| **CloudFront** | Data transfer + requests (low traffic) | ~$2 |
| **ECR** | Storage (5 images × ~100 MB) | ~$0.50 |
| **CloudWatch Logs** | 7-day retention (minimal logs) | ~$1 |
| **Data Transfer** | Inter-AZ, to Internet | ~$5 |
| **Total** | | **~$78/month** |

### Cost Optimization Opportunities

1. **Single NAT Gateway**: Already implemented (saves ~$32/month vs per-AZ)
2. **Fargate Spot**: Use for dev/staging (saves 50%)
3. **VPC Endpoints**: Add S3/ECR endpoints to reduce NAT costs
4. **CloudFront Price Class**: Already using 100 (US/CA/EU only)
5. **Reserved Capacity**: Not applicable for Fargate
6. **Log Retention**: Already 7 days (minimal cost)

### Further Optimization (for non-prod)

```hcl
# Development environment
desired_count = 1          # Save ~$7.50/month
vpc_endpoints = true       # Save ~$5-10/month on NAT transfer
cloudwatch_retention = 3   # Save ~$0.50/month
```

## Scalability

### Horizontal Scaling

- **ECS Service**: Auto-scaling based on CPU/memory/request count
- **ALB**: Automatically scales (managed by AWS)
- **CloudFront**: Global edge network (automatic)

### Vertical Scaling

```hcl
# Increase task resources if needed
task_cpu    = 512   # 0.5 vCPU
task_memory = 1024  # 1 GB
```

### High Availability

- **Multi-AZ**: Resources deployed across 2 availability zones
- **ALB**: Automatic failover between AZs
- **ECS**: Tasks distributed across AZs
- **NAT Gateway**: Single point (cost optimization vs HA trade-off)

### Production HA Improvements

For mission-critical production:

```hcl
# Add NAT Gateway per AZ
resource "aws_nat_gateway" "this" {
  count = length(var.availability_zones)
  # ... configuration
}

# Increase task count
desired_count = 3  # or more

# Enable auto-scaling
resource "aws_appautoscaling_target" "ecs" {
  # ... auto-scaling configuration
}
```

## Monitoring & Observability

### CloudWatch Metrics (Automatic)

- **ECS**:
  - CPU utilization
  - Memory utilization
  - Task count
- **ALB**:
  - Request count
  - Target response time
  - Healthy/unhealthy host count
- **CloudFront**:
  - Request count
  - Cache hit rate
  - Error rate

### CloudWatch Logs

- **Location**: `/ecs/ip-viewer-prod`
- **Contents**: Container stdout/stderr
- **Retention**: 7 days

### Container Insights

- **Enabled**: Yes (on ECS cluster)
- **Provides**: Enhanced metrics and dashboards

### Recommended Alarms

```bash
# ECS task unhealthy
# ALB unhealthy target count > 0
# CloudWatch log errors
# ECS service desired != running
```

## Disaster Recovery

### Backup Strategy

- **State Files**: Store in S3 with versioning (recommended)
- **ECR Images**: Lifecycle policy keeps last 5 versions
- **Configuration**: Version controlled in Git

### Recovery Procedures

1. **Single Task Failure**: ECS auto-restarts (automatic)
2. **AZ Failure**: Tasks in other AZ continue serving (automatic)
3. **Complete Infrastructure Loss**: Redeploy from Terraform
4. **Configuration Rollback**: Revert Git commit, apply previous version

### RTO/RPO

- **RTO** (Recovery Time Objective): ~15 minutes (Terraform apply)
- **RPO** (Recovery Point Objective): Last Git commit (near-zero)

## Compliance & Governance

### Tagging Strategy

All resources tagged with:
- `Environment`: prod/staging/dev
- `Application`: ip-viewer
- `ManagedBy`: Terraform

### Security Scanning

```bash
# Run before deployment
cd terraform
trivy config .
checkov -d .
```

### Audit Trail

- **CloudTrail**: All AWS API calls logged
- **VPC Flow Logs**: Network traffic (optional, not enabled)
- **ALB Access Logs**: Request logging (optional, not enabled)

## Maintenance

### Routine Tasks

1. **Weekly**: Review CloudWatch metrics
2. **Monthly**: Check ECR image vulnerabilities
3. **Quarterly**: Review and update Terraform providers
4. **Yearly**: Review architecture for cost optimization

### Updates

```bash
# Update Terraform providers
terraform init -upgrade

# Update application
# 1. Build new image
# 2. Push to ECR
# 3. Update ECS service (automated by CI/CD)
```

## Future Enhancements

### Phase 1: SSL/TLS
- Add ACM certificate
- Configure custom domain
- Update CloudFront to use certificate
- Update ALB listener to HTTPS

### Phase 2: Enhanced Monitoring
- CloudWatch dashboards
- SNS alerts
- PagerDuty integration
- X-Ray tracing

### Phase 3: Advanced Security
- WAF rules on CloudFront
- VPC Flow Logs
- ALB access logs to S3
- Secrets Manager for sensitive configs

### Phase 4: Performance
- ElastiCache for session storage
- CloudFront caching optimization
- VPC Endpoints for S3/ECR
- Connection pooling

### Phase 5: Cost Optimization
- Fargate Spot for non-prod
- Compute Savings Plans
- S3 VPC Endpoint
- ECR VPC Endpoint

## References

- [AWS ECS Best Practices](https://docs.aws.amazon.com/AmazonECS/latest/bestpracticesguide/intro.html)
- [Terraform Best Practices](https://www.terraform-best-practices.com/)
- [AWS Well-Architected Framework](https://aws.amazon.com/architecture/well-architected/)
