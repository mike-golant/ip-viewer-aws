#!/usr/bin/env python3
"""
Simple web app that displays the client's IP address.
Extracts IP from X-Forwarded-For header (CloudFront/ALB) or falls back to remote address.
"""

from flask import Flask, request, render_template_string

app = Flask(__name__)

# HTML template with modern styling
HTML_TEMPLATE = """
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Your IP Address</title>
    <style>
        * {
            margin: 0;
            padding: 0;
            box-sizing: border-box;
        }
        body {
            font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, Oxygen, Ubuntu, Cantarell, sans-serif;
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            min-height: 100vh;
            display: flex;
            align-items: center;
            justify-content: center;
            padding: 20px;
        }
        .container {
            background: white;
            border-radius: 20px;
            box-shadow: 0 20px 60px rgba(0, 0, 0, 0.3);
            padding: 60px 40px;
            text-align: center;
            max-width: 600px;
            width: 100%;
        }
        h1 {
            color: #333;
            font-size: 2.5rem;
            margin-bottom: 30px;
            font-weight: 700;
        }
        .ip-display {
            background: linear-gradient(135deg, #667eea 0%, #764ba2 100%);
            color: white;
            padding: 30px;
            border-radius: 15px;
            font-size: 2rem;
            font-weight: 600;
            margin: 30px 0;
            word-break: break-all;
            box-shadow: 0 10px 30px rgba(102, 126, 234, 0.4);
        }
        .info {
            color: #666;
            font-size: 0.9rem;
            margin-top: 20px;
            line-height: 1.6;
        }
        .badge {
            display: inline-block;
            background: #e3f2fd;
            color: #1976d2;
            padding: 5px 15px;
            border-radius: 20px;
            font-size: 0.85rem;
            margin-top: 15px;
        }
    </style>
</head>
<body>
    <div class="container">
        <h1>Your IP Address</h1>
        <div class="ip-display">{{ ip_address }}</div>
        <div class="info">
            <p>This is your public IP address as seen by our server.</p>
            <div class="badge">Detected from: {{ source }}</div>
        </div>
    </div>
</body>
</html>
"""


def get_client_ip():
    """
    Extract the client's IP address from request headers.
    
    Priority:
    1. X-Forwarded-For header (CloudFront/ALB) - use first IP
    2. X-Real-IP header (fallback)
    3. request.remote_addr (direct connection)
    
    Returns:
        tuple: (ip_address, source_description)
    """
    # Check X-Forwarded-For header (CloudFront and ALB add this)
    x_forwarded_for = request.headers.get('X-Forwarded-For')
    if x_forwarded_for:
        # X-Forwarded-For can contain multiple IPs: "client, proxy1, proxy2"
        # The first IP is the original client IP
        ip_address = x_forwarded_for.split(',')[0].strip()
        return ip_address, "X-Forwarded-For header"
    
    # Check X-Real-IP header (some proxies use this)
    x_real_ip = request.headers.get('X-Real-IP')
    if x_real_ip:
        return x_real_ip.strip(), "X-Real-IP header"
    
    # Fallback to remote address (direct connection)
    return request.remote_addr, "Direct connection"


@app.route('/')
def index():
    """Main route that displays the client's IP address."""
    ip_address, source = get_client_ip()
    return render_template_string(HTML_TEMPLATE, ip_address=ip_address, source=source)


@app.route('/health')
def health():
    """Health check endpoint for ALB target group."""
    return {'status': 'healthy'}, 200


@app.route('/api/ip')
def api_ip():
    """JSON API endpoint for programmatic access."""
    ip_address, source = get_client_ip()
    return {
        'ip': ip_address,
        'source': source
    }


if __name__ == '__main__':
    # Run on port 8080 with host 0.0.0.0 to accept external connections
    app.run(host='0.0.0.0', port=8080, debug=False)
