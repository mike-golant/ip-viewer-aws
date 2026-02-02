# IP Viewer Project - Complete Structure

## Project Overview

A production-ready IP address viewer application deployed on AWS using Docker, Terraform, and ECS Fargate.

## Directory Structure

```
interw/
│
├── app/                              # Application code
│   ├── app.py                        # Flask application (IP viewer)
│   ├── Dockerfile                    # Multi-stage Docker build
│   ├── requirements.txt              # Python dependencies
│   ├── .dockerignore                 # Docker ignore rules
│   └── README.md                     # Application documentation
│
├── terraform/                        # Infrastructure as Code
│   ├── Core Configuration Files
│   │   ├── versions.tf               # Terraform & provider versions
│   │   ├── main.tf                   # Provider configuration
│   │   ├── variables.tf              # Input variables (12 vars)
│   │   └── outputs.tf                # Output values (8 outputs)
│   │
│   ├── Infrastructure Files
│   │   ├── ecr.tf                    # ECR repository & lifecycle
│   │   ├── vpc.tf                    # VPC, subnets, NAT, SGs
│   │   ├── alb.tf                    # Application Load Balancer
│   │   ├── ecs.tf                    # ECS cluster & service
│   │   └── cloudfront.tf             # CloudFront distribution
│   │
│   ├── Documentation
│   │   ├── README.md                 # Main documentation
│   │   ├── ARCHITECTURE.md           # Detailed architecture
│   │   ├── DEPLOYMENT_GUIDE.md       # Step-by-step guide
│   │   └── QUICK_REFERENCE.md        # Command reference
│   │
│   ├── Configuration Examples
│   │   ├── terraform.tfvars.example  # Variable examples
│   │   └── .gitignore                # Git ignore rules
│   │
│   └── Generated Files
│       ├── .terraform/               # Provider plugins
│       └── .terraform.lock.hcl       # Provider lock file
│
├── Project Documentation
│   ├── plan.md                       # Original implementation plan
│   ├── PHASE3_COMPLETION_SUMMARY.md  # Phase 3 completion report
│   ├── PROJECT_STRUCTURE.md          # This file
│   ├── terraform.mdc                 # Terraform notes
│   ├── github-actions.mdc            # CI/CD notes
│   └── exercise.pdf                  # Original exercise
│
└── Future Additions (Phase 4)
    └── .github/
        └── workflows/
            └── deploy.yml            # CI/CD pipeline (TODO)
```

## Component Summary

### Application Layer (app/)

**Technology**: Python Flask + Docker

**Files**: 5 files
- `app.py` - 146 lines - Flask web application
- `Dockerfile` - 45 lines - Multi-stage Docker build
- `requirements.txt` - Dependencies
- `.dockerignore` - Docker ignore rules
- `README.md` - Application documentation

**Features**:
- IP address detection from X-Forwarded-For header
- Beautiful modern UI with gradient design
- Health check endpoint (/health)
- JSON API endpoint (/api/ip)
- Non-root container user (security)
- Port 8080 exposure

### Infrastructure Layer (terraform/)

**Technology**: Terraform + AWS

**Files**: 14 files
- **9 Terraform files** (.tf) - 500+ lines of IaC
- **4 Documentation files** - Comprehensive guides
- **1 Configuration example** - terraform.tfvars.example

**Infrastructure Resources**:
- 1 VPC with 4 subnets (2 public, 2 private)
- 1 NAT Gateway + 1 Elastic IP
- 2 Security Groups (ALB, ECS)
- 1 ECR Repository with lifecycle policy
- 1 Application Load Balancer + Target Group
- 1 ECS Fargate Cluster + Service
- 2 IAM Roles (execution, task)
- 1 CloudFront Distribution
- 1 CloudWatch Log Group

**Total AWS Resources**: ~28 resources when deployed

### Documentation

**Files**: 8 comprehensive documentation files

1. **Application Documentation**
   - `app/README.md` - How to run/test the app

2. **Infrastructure Documentation**
   - `terraform/README.md` - Main documentation (166 lines)
   - `terraform/ARCHITECTURE.md` - Architecture details (517 lines)
   - `terraform/DEPLOYMENT_GUIDE.md` - Step-by-step deployment (410 lines)
   - `terraform/QUICK_REFERENCE.md` - Command reference (430 lines)

3. **Project Documentation**
   - `plan.md` - Implementation plan (152 lines)
   - `PHASE3_COMPLETION_SUMMARY.md` - Completion report (285 lines)
   - `PROJECT_STRUCTURE.md` - This file

**Total Documentation**: 1,900+ lines

## Technology Stack

### Frontend/Application
- **Language**: Python 3.11
- **Framework**: Flask
- **Styling**: Modern CSS with gradients
- **Containerization**: Docker (multi-stage build)

### Infrastructure
- **IaC**: Terraform 1.9+
- **Cloud Provider**: AWS
- **Container Orchestration**: ECS Fargate
- **Load Balancing**: Application Load Balancer
- **CDN**: CloudFront
- **Container Registry**: ECR
- **Logging**: CloudWatch Logs
- **Networking**: VPC, NAT Gateway

### CI/CD (Phase 4 - TODO)
- **Pipeline**: GitHub Actions
- **Automation**: Build, Push, Deploy
- **Cache Invalidation**: CloudFront

## Key Features

### Security
✅ Private subnets for compute (no public IPs)
✅ Security groups with least privilege
✅ IAM roles (no hardcoded credentials)
✅ ECR image scanning
✅ Non-root container user
✅ X-Forwarded-For header validation

### High Availability
✅ Multi-AZ deployment (2 AZs)
✅ Multiple ECS tasks (2+)
✅ ALB with health checks
✅ Auto-restart on failure

### Scalability
✅ CloudFront global CDN
✅ Fargate serverless scaling
✅ ALB automatic scaling
✅ Ready for auto-scaling policies

### Cost Optimization
✅ Single NAT Gateway (saves ~$32/month)
✅ Minimal Fargate sizing (256 CPU / 512 MB)
✅ CloudFront Price Class 100 (US/CA/EU)
✅ ECR lifecycle policy (keep 5 images)
✅ 7-day log retention

### Observability
✅ CloudWatch Logs integration
✅ Container Insights enabled
✅ Health check endpoints
✅ CloudWatch metrics (automatic)

### Best Practices
✅ Terraform best practices (terraform-skill)
✅ 12-factor app methodology
✅ Infrastructure as Code
✅ Version pinning
✅ Comprehensive documentation
✅ Git version control

## Phases Status

| Phase | Description | Status | Files |
|-------|-------------|--------|-------|
| **Phase 1** | Project Structure | ✅ Complete | Directory layout |
| **Phase 2** | Application Development | ✅ Complete | 5 files (app/) |
| **Phase 3** | Terraform Infrastructure | ✅ Complete | 14 files (terraform/) |
| **Phase 4** | GitHub Actions CI/CD | ⏳ Pending | .github/workflows/ |
| **Phase 5** | Deployment & Testing | ⏳ Pending | Cloud deployment |
| **Phase 6** | Verification | ⏳ Pending | Testing |

## Statistics

### Code Statistics
- **Terraform Code**: ~500 lines
- **Python Code**: ~150 lines
- **Documentation**: ~1,900 lines
- **Total Files**: 27+ files
- **AWS Resources**: ~28 resources

### Development Time
- **Phase 2 (App)**: ✅ Completed
- **Phase 3 (Terraform)**: ✅ Completed
- **Estimated Total**: ~3-4 hours (for Phases 2-3)

### Cost Estimate
- **Monthly**: ~$78/month (US East 1)
- **Yearly**: ~$936/year
- **Optimization**: Already applied (single NAT, minimal sizing)

## Usage

### Quick Start (Development)

```bash
# 1. Test application locally
cd app
pip install -r requirements.txt
python app.py
# Visit http://localhost:8080

# 2. Test with Docker
docker build -t ip-viewer .
docker run -p 8080:8080 ip-viewer
# Visit http://localhost:8080
```

### Deployment (Production)

```bash
# 1. Initialize Terraform
cd terraform
terraform init

# 2. Deploy (see DEPLOYMENT_GUIDE.md for full steps)
terraform apply

# 3. Get CloudFront URL
terraform output cloudfront_url
```

### Update Application

```bash
# 1. Make changes to app
cd app
# Edit app.py

# 2. Build and push
docker build -t ip-viewer .
ECR_URL=$(cd ../terraform && terraform output -raw ecr_repository_url)
docker tag ip-viewer:latest ${ECR_URL}:latest
docker push ${ECR_URL}:latest

# 3. Force new deployment
aws ecs update-service \
  --cluster $(cd ../terraform && terraform output -raw ecs_cluster_name) \
  --service $(cd ../terraform && terraform output -raw ecs_service_name) \
  --force-new-deployment
```

## Architecture Highlights

### Request Flow
```
User Browser
    ↓
CloudFront (HTTPS)
    ↓
ALB (HTTP)
    ↓
ECS Fargate Task (Port 8080)
    ↓
Flask App (Extract IP from X-Forwarded-For)
    ↓
Response with IP Address
```

### Network Architecture
```
Internet
    ↓
Internet Gateway
    ↓
Public Subnets (10.0.0.0/24, 10.0.1.0/24)
    ├── Application Load Balancer
    └── NAT Gateway
        ↓
Private Subnets (10.0.100.0/24, 10.0.101.0/24)
    └── ECS Fargate Tasks (2x)
```

### Security Layers
```
1. CloudFront (Edge Protection)
2. ALB Security Group (80/443 from Internet)
3. ECS Security Group (8080 from ALB only)
4. Private Subnet (No public IPs)
5. IAM Roles (No hardcoded credentials)
```

## Testing

### Local Testing
```bash
# Test Flask app
cd app
python app.py
curl http://localhost:8080

# Test Docker
docker build -t ip-viewer .
docker run -p 8080:8080 ip-viewer
curl http://localhost:8080
```

### Infrastructure Testing
```bash
# Validate Terraform
cd terraform
terraform init
terraform validate
terraform fmt -check

# Plan (dry-run)
terraform plan
```

### Production Testing (After Deployment)
```bash
# Test CloudFront URL
curl $(cd terraform && terraform output -raw cloudfront_url)

# Test health endpoint
curl $(cd terraform && terraform output -raw cloudfront_url)/health

# Test API endpoint
curl $(cd terraform && terraform output -raw cloudfront_url)/api/ip
```

## Next Steps

### Immediate (Phase 4)
1. ✅ Complete Terraform infrastructure
2. ⏳ Set up GitHub Actions CI/CD
3. ⏳ Deploy to AWS
4. ⏳ Verify and test

### Short-term Enhancements
- Custom domain with Route 53
- ACM certificate for HTTPS
- CloudWatch alarms
- Auto-scaling policies

### Long-term Enhancements
- WAF rules for security
- VPC endpoints (cost optimization)
- Multi-region deployment
- Blue/green deployments
- Advanced monitoring & alerting

## Documentation Index

| Document | Purpose | Lines | Location |
|----------|---------|-------|----------|
| plan.md | Implementation plan | 152 | `/plan.md` |
| app/README.md | App documentation | 166 | `/app/README.md` |
| terraform/README.md | Main TF docs | 300+ | `/terraform/README.md` |
| ARCHITECTURE.md | Architecture details | 517 | `/terraform/ARCHITECTURE.md` |
| DEPLOYMENT_GUIDE.md | Step-by-step guide | 410 | `/terraform/DEPLOYMENT_GUIDE.md` |
| QUICK_REFERENCE.md | Command reference | 430 | `/terraform/QUICK_REFERENCE.md` |
| PHASE3_COMPLETION_SUMMARY.md | Completion report | 285 | `/PHASE3_COMPLETION_SUMMARY.md` |
| PROJECT_STRUCTURE.md | This document | 350+ | `/PROJECT_STRUCTURE.md` |

**Total Documentation**: ~2,600+ lines

## Contributing

When making changes:

1. **Application Changes**:
   - Update `app/app.py`
   - Test locally: `python app.py`
   - Test with Docker: `docker build && docker run`
   - Update `app/README.md` if needed

2. **Infrastructure Changes**:
   - Update appropriate `.tf` file
   - Run `terraform fmt`
   - Run `terraform validate`
   - Test with `terraform plan`
   - Update documentation if needed

3. **Documentation Changes**:
   - Update relevant `.md` file
   - Ensure consistency across docs
   - Check markdown formatting

## Support

- **Issues**: Review `DEPLOYMENT_GUIDE.md` troubleshooting section
- **Questions**: Check `QUICK_REFERENCE.md` for common scenarios
- **Architecture**: See `ARCHITECTURE.md` for detailed explanations
- **Commands**: See `QUICK_REFERENCE.md` for one-liners

## License

This is a demonstration project for interview purposes.

## Version

**Project Version**: 1.0.0
**Terraform Version**: 1.9+
**AWS Provider Version**: 5.0+
**Python Version**: 3.11+
**Last Updated**: 2026-02-02

---

**Project Status**: Phase 3 Complete ✅ | Ready for Phase 4 (CI/CD) ⏳
