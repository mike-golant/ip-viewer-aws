# CI/CD Workflow Diagram

## Complete Deployment Flow

```
┌─────────────────────────────────────────────────────────────────┐
│                     DEVELOPER WORKFLOW                           │
└─────────────────────────────────────────────────────────────────┘

    Developer makes changes
           │
           ├─► Edit app/app.py
           ├─► Test locally
           └─► Commit to feature branch
           │
           ▼
    Create Pull Request
           │
           ├─► Code review
           ├─► Approval
           └─► Merge to main
           │
           ▼
┌──────────────────────────────────────────────────────────────────┐
│                  GITHUB ACTIONS TRIGGER                          │
│  Event: push to main branch                                      │
└──────────────────────────────────────────────────────────────────┘
           │
           ▼
┌──────────────────────────────────────────────────────────────────┐
│ STEP 1: Checkout Code                                            │
│  ├─ actions/checkout@v4                                          │
│  └─ Gets latest code from repository                             │
└──────────────────────────────────────────────────────────────────┘
           │
           ▼
┌──────────────────────────────────────────────────────────────────┐
│ STEP 2: Configure AWS Credentials                                │
│  ├─ OIDC: Assume role with web identity                         │
│  │   └─ No long-lived credentials!                              │
│  │                                                               │
│  └─ OR IAM User: Access key authentication                      │
│      └─ For simpler setups                                      │
└──────────────────────────────────────────────────────────────────┘
           │
           ▼
┌──────────────────────────────────────────────────────────────────┐
│ STEP 3: Login to Amazon ECR                                      │
│  ├─ Get ECR authorization token                                  │
│  ├─ Configure Docker client                                      │
│  └─ Ready to push images                                         │
└──────────────────────────────────────────────────────────────────┘
           │
           ▼
┌──────────────────────────────────────────────────────────────────┐
│ STEP 4: Build Docker Image                                       │
│  ├─ Use app/Dockerfile                                           │
│  ├─ Multi-stage build for optimization                           │
│  ├─ Tag with commit SHA: 123abc456                              │
│  └─ Tag with: latest                                             │
│                                                                   │
│  Example:                                                         │
│    123456789012.dkr.ecr.us-east-1.amazonaws.com/ip-viewer:abc123│
│    123456789012.dkr.ecr.us-east-1.amazonaws.com/ip-viewer:latest│
└──────────────────────────────────────────────────────────────────┘
           │
           ▼
┌──────────────────────────────────────────────────────────────────┐
│ STEP 5: Push Image to ECR                                        │
│  ├─ Push SHA-tagged image                                        │
│  ├─ Push latest-tagged image                                     │
│  └─ Images now available for ECS                                 │
└──────────────────────────────────────────────────────────────────┘
           │
           ▼
┌──────────────────────────────────────────────────────────────────┐
│ STEP 6: Download Current Task Definition                         │
│  ├─ Query ECS for current service task definition                │
│  ├─ Save to task-definition.json                                 │
│  └─ Preserve existing configuration                              │
└──────────────────────────────────────────────────────────────────┘
           │
           ▼
┌──────────────────────────────────────────────────────────────────┐
│ STEP 7: Update Task Definition                                   │
│  ├─ Replace image URI with new SHA tag                           │
│  ├─ Keep all other settings                                      │
│  ├─ Container name: ip-viewer                                    │
│  └─ New task definition version created                          │
└──────────────────────────────────────────────────────────────────┘
           │
           ▼
┌──────────────────────────────────────────────────────────────────┐
│ STEP 8: Deploy to ECS                                            │
│  ├─ Register new task definition                                 │
│  ├─ Update ECS service                                           │
│  ├─ ECS starts new tasks with new image                          │
│  ├─ Wait for tasks to pass health checks                         │
│  ├─ Drain connections from old tasks                             │
│  ├─ Stop old tasks                                               │
│  └─ Wait for service stability (up to 10 minutes)                │
│                                                                   │
│  Rolling deployment:                                              │
│    Old tasks: [████████] → [████░░░░] → [░░░░░░░░]              │
│    New tasks: [░░░░░░░░] → [░░░░████] → [████████]              │
└──────────────────────────────────────────────────────────────────┘
           │
           ▼
┌──────────────────────────────────────────────────────────────────┐
│ STEP 9: Invalidate CloudFront Cache                              │
│  ├─ Create invalidation for path: /*                             │
│  ├─ CloudFront clears edge caches                                │
│  ├─ Next requests get fresh content                              │
│  └─ Propagation: 1-5 minutes                                     │
└──────────────────────────────────────────────────────────────────┘
           │
           ▼
┌──────────────────────────────────────────────────────────────────┐
│ STEP 10: Deployment Summary                                      │
│  ├─ Display image URI                                            │
│  ├─ Show cluster and service names                               │
│  ├─ Confirm cache invalidation                                   │
│  └─ Mark deployment as successful                                │
└──────────────────────────────────────────────────────────────────┘
           │
           ▼
┌──────────────────────────────────────────────────────────────────┐
│                    DEPLOYMENT COMPLETE ✅                        │
│                                                                   │
│  ✓ New code is live                                              │
│  ✓ Users get updated version                                     │
│  ✓ Old version preserved for rollback                            │
│  ✓ Zero downtime achieved                                        │
└──────────────────────────────────────────────────────────────────┘


┌─────────────────────────────────────────────────────────────────┐
│                    CONCURRENT PROCESSES                          │
└─────────────────────────────────────────────────────────────────┘

During Deployment:
├─► ECS gradually replaces tasks
├─► ALB health checks verify new tasks
├─► CloudFront continues serving cached content
└─► CloudWatch logs all activities


┌─────────────────────────────────────────────────────────────────┐
│                     ERROR HANDLING                               │
└─────────────────────────────────────────────────────────────────┘

If any step fails:
├─► Workflow stops immediately
├─► No changes applied to production
├─► Old version keeps running
├─► Error logged in GitHub Actions
├─► Developer notified via GitHub
└─► Manual intervention required


┌─────────────────────────────────────────────────────────────────┐
│                  TIMING BREAKDOWN                                │
└─────────────────────────────────────────────────────────────────┘

Typical deployment timeline:

00:00 - Checkout code                    (10 seconds)
00:10 - Configure AWS                     (5 seconds)
00:15 - Login to ECR                      (5 seconds)
00:20 - Build Docker image                (60-90 seconds)
01:50 - Push to ECR                       (30-60 seconds)
02:40 - Download task definition          (5 seconds)
02:45 - Update task definition            (5 seconds)
02:50 - Deploy to ECS                     (120-300 seconds)
07:50 - Invalidate CloudFront             (10 seconds)
08:00 - Summary                           (5 seconds)

Total: ~3-8 minutes (depends on ECS deployment)


┌─────────────────────────────────────────────────────────────────┐
│                 AWS SERVICE INTERACTION                          │
└─────────────────────────────────────────────────────────────────┘

GitHub Actions
      │
      ├──[OIDC Auth]──────────► AWS STS
      │                              │
      │                              ├─► Temporary credentials
      │                              └─► Valid for 1 hour
      │
      ├──[Docker Push]───────────► ECR
      │                              └─► Stores container images
      │
      ├──[Task Update]───────────► ECS
      │                              ├─► Pulls image from ECR
      │                              ├─► Starts new tasks
      │                              ├─► Registers with ALB
      │                              └─► Stops old tasks
      │
      └──[Cache Clear]───────────► CloudFront
                                     ├─► Invalidates edge caches
                                     └─► Pulls fresh from ALB


┌─────────────────────────────────────────────────────────────────┐
│                TRAFFIC FLOW DURING DEPLOYMENT                    │
└─────────────────────────────────────────────────────────────────┘

Before Deployment:
    User → CloudFront → ALB → Old Tasks (v1)

During Deployment (Rolling):
    User → CloudFront → ALB ─┬─► Old Tasks (v1) [draining]
                             └─► New Tasks (v2) [healthy]

After Deployment:
    User → CloudFront → ALB → New Tasks (v2)


┌─────────────────────────────────────────────────────────────────┐
│                    ROLLBACK PROCEDURE                            │
└─────────────────────────────────────────────────────────────────┘

If issues detected after deployment:

Manual Rollback:
    1. Get previous task definition number
       aws ecs list-task-definitions --family ip-viewer --sort DESC

    2. Update service to previous version
       aws ecs update-service \
         --cluster ip-viewer-prod \
         --service ip-viewer-prod \
         --task-definition ip-viewer-prod:N-1

    3. Invalidate CloudFront cache
       aws cloudfront create-invalidation \
         --distribution-id DIST_ID \
         --paths "/*"

Automated Rollback (Future):
    - Monitor error rates
    - Auto-rollback on threshold breach
    - Requires CloudWatch alarms + Lambda


┌─────────────────────────────────────────────────────────────────┐
│                  MONITORING POINTS                               │
└─────────────────────────────────────────────────────────────────┘

GitHub Actions:
    ├─► Workflow status
    ├─► Step-by-step logs
    ├─► Deployment duration
    └─► Failure notifications

AWS CloudWatch:
    ├─► ECS task logs (/ecs/ip-viewer-prod)
    ├─► Container stdout/stderr
    ├─► Deployment events
    └─► Error tracking

AWS ECS:
    ├─► Service events
    ├─► Task health status
    ├─► Deployment status
    └─► Resource utilization

AWS CloudFront:
    ├─► Cache hit ratio
    ├─► Request count
    ├─► Error rates (4xx/5xx)
    └─► Invalidation status


┌─────────────────────────────────────────────────────────────────┐
│                 SECURITY CHECKPOINTS                             │
└─────────────────────────────────────────────────────────────────┘

1. GitHub Branch Protection
   ├─► Require pull request reviews
   ├─► Require status checks
   └─► Prevent force push to main

2. AWS OIDC
   ├─► Temporary credentials only
   ├─► Branch-restricted trust policy
   └─► Automatic expiration

3. IAM Permissions
   ├─► Minimal required permissions
   ├─► Conditional PassRole
   └─► Audit trail in CloudTrail

4. Container Security
   ├─► ECR image scanning
   ├─► Non-root user
   ├─► Minimal base image
   └─► No secrets in image

5. Network Security
   ├─► Tasks in private subnet
   ├─► Security group restrictions
   ├─► No direct internet access
   └─► NAT Gateway for outbound


┌─────────────────────────────────────────────────────────────────┐
│              WHAT HAPPENS ON FIRST DEPLOYMENT                    │
└─────────────────────────────────────────────────────────────────┘

First time running the workflow:

1. ✓ Checks out code
2. ✓ Authenticates to AWS
3. ✓ Logs into ECR
4. ✓ Builds Docker image
5. ✓ Pushes to ECR (may take longer - first push)
6. ✓ Downloads task definition
7. ✓ Updates with new image
8. ⏱ Deploys to ECS (may take 5-10 minutes)
   - ECS pulls image from ECR (first pull is slower)
   - Starts new tasks
   - Waits for health checks
   - Registers with ALB
9. ✓ Invalidates CloudFront
10. ✓ Shows summary

Note: First deployment is slower due to:
- Docker layer caching not present
- ECR image pull takes longer
- ECS cold start

Subsequent deployments are faster (2-5 minutes).


┌─────────────────────────────────────────────────────────────────┐
│                       COST IMPACT                                │
└─────────────────────────────────────────────────────────────────┘

Per Deployment:

GitHub Actions:
    ├─► Runtime: 3-8 minutes
    ├─► Cost: $0 (within free tier)
    └─► 2,000 minutes/month free

AWS ECR:
    ├─► Image storage: ~50MB
    ├─► Cost: ~$0.005 per image
    └─► Data transfer to ECS: Free

AWS ECS:
    ├─► Deployment: No additional charge
    ├─► Task runs: Same as before
    └─► No downtime cost

AWS CloudFront:
    ├─► Invalidation: Free (first 1,000/month)
    └─► Cache miss during deploy: Minimal

Total Additional Cost: < $0.01 per deployment
```

## Quick Reference

### Workflow File
`.github/workflows/deploy.yml`

### Required Secrets
- `AWS_REGION`
- `AWS_ROLE_ARN` (OIDC) or `AWS_ACCESS_KEY_ID` + `AWS_SECRET_ACCESS_KEY` (IAM)
- `ECR_REPOSITORY`
- `ECS_CLUSTER_NAME`
- `ECS_SERVICE_NAME`
- `CLOUDFRONT_DISTRIBUTION_ID`

### Trigger
- Automatic: Push to `main`
- Manual: GitHub Actions → Run workflow

### Duration
- Typical: 3-5 minutes
- First time: 5-10 minutes
- Max wait: 15 minutes (if ECS deployment is slow)

### Monitoring
- GitHub: Actions tab
- AWS: ECS Console, CloudWatch Logs
- Application: CloudFront URL

### Support
See `.github/CICD_SETUP.md` for troubleshooting
