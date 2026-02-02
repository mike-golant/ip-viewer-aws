# IP Viewer Application

A simple Python Flask web application that displays the client's IP address.

## Features

- Extracts client IP from `X-Forwarded-For` header (CloudFront/ALB)
- Falls back to `X-Real-IP` or direct connection if needed
- Modern, responsive UI
- JSON API endpoint available
- Health check endpoint for load balancers
- Runs as non-root user in container
- Multi-stage Docker build for smaller image size

## How It Works

### IP Detection Logic

The application detects the client IP address using the following priority:

1. **X-Forwarded-For header** (primary method)
   - CloudFront and ALB both add this header
   - Contains comma-separated list of IPs: `client_ip, proxy1_ip, proxy2_ip`
   - The **first IP** in the list is the original client IP
   - Example: `203.0.113.1, 10.0.1.5` → extracts `203.0.113.1`

2. **X-Real-IP header** (fallback)
   - Some reverse proxies use this header
   - Contains single IP address

3. **Remote address** (last resort)
   - Direct connection IP from the socket
   - Used when no proxy headers are present

### Request Flow

```
Client (203.0.113.1)
    ↓
CloudFront (adds X-Forwarded-For: 203.0.113.1)
    ↓
ALB (appends to X-Forwarded-For: 203.0.113.1, <CF-IP>)
    ↓
ECS Task (app.py extracts first IP: 203.0.113.1)
```

## Running Locally

### Prerequisites

- Python 3.11+
- Docker (for containerized testing)

### Run with Python

```bash
# Install dependencies
pip install -r requirements.txt

# Run the application
python app.py
```

The application will start on `http://localhost:8080`

### Run with Docker

```bash
# Build the image
docker build -t ip-viewer .

# Run the container
docker run -p 8080:8080 ip-viewer
```

Visit `http://localhost:8080` in your browser.

### Test IP Detection Locally

To test the X-Forwarded-For header locally:

```bash
# Using curl
curl -H "X-Forwarded-For: 198.51.100.1, 203.0.113.1" http://localhost:8080/

# Using httpie
http GET http://localhost:8080/ X-Forwarded-For:"198.51.100.1, 203.0.113.1"
```

The app should display `198.51.100.1` (the first IP in the list).

## API Endpoints

### GET /
Main HTML page displaying the IP address with styled UI.

### GET /health
Health check endpoint for load balancer target groups.

**Response:**
```json
{
  "status": "healthy"
}
```

### GET /api/ip
JSON API endpoint for programmatic access.

**Response:**
```json
{
  "ip": "203.0.113.1",
  "source": "X-Forwarded-For header"
}
```

## Docker Image Details

- **Base image:** python:3.11-slim
- **Multi-stage build:** Reduces final image size
- **Non-root user:** Runs as user `appuser` (UID 1000)
- **Port:** 8080
- **Health check:** Built-in Docker health check on `/health` endpoint
- **Image size:** ~150 MB (approximate)

## Security Features

- Runs as non-root user (appuser)
- Minimal base image (slim variant)
- No unnecessary packages
- .dockerignore to prevent sensitive files in image
- Health checks enabled

## Environment Variables

None required - the application uses sensible defaults.

## Troubleshooting

### IP shows as 127.0.0.1 or container IP

This happens when running locally without a reverse proxy. The X-Forwarded-For header won't be present in direct connections.

**Solution:** Use curl with a custom header (see "Test IP Detection Locally" above) or deploy behind CloudFront/ALB.

### Port already in use

If port 8080 is already in use:

```bash
# Use a different port
docker run -p 9090:8080 ip-viewer

# Or kill the process using port 8080
lsof -ti:8080 | xargs kill -9
```

## Production Deployment

This application is designed to run on AWS ECS Fargate behind:
- CloudFront (CDN and DDoS protection)
- Application Load Balancer (health checks and routing)

See the main project README for full deployment instructions.
