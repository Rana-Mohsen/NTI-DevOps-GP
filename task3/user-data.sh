#!/bin/bash
set -Eeuo pipefail

# Send all output to the cloud-init log
exec > >(tee -a /var/log/nti-deployment.log) 2>&1

echo "===== Starting NTI application deployment ====="

# 1. Configuration
AWS_REGION="eu-north-1"
AWS_ACCOUNT_ID="YOUR_AWS_ACCOUNT_ID"
ECR_IMAGE="${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com/nti-devops-app:latest"
SECRET_ID="nti-devops-rds-secret"

APP_DIR="/opt/nti-devops"
ENV_FILE="${APP_DIR}/app.env"
CONTAINER_NAME="nti-flask-app"

# 2. Install required packages
dnf update -y
dnf install -y docker nginx jq awscli-2

# 3. Start Docker
systemctl enable --now docker

# 4. Authenticate to ECR using the EC2 IAM role
aws ecr get-login-password --region "$AWS_REGION" \
  | docker login \
      --username AWS \
      --password-stdin "${AWS_ACCOUNT_ID}.dkr.ecr.${AWS_REGION}.amazonaws.com"

# 5. Pull the Flask application image
docker pull "$ECR_IMAGE"

# 6. Retrieve database credentials from Secrets Manager
mkdir -p "$APP_DIR"
umask 077

aws secretsmanager get-secret-value \
  --secret-id "$SECRET_ID" \
  --region "$AWS_REGION" \
  --query SecretString \
  --output text \
  | jq -er '
      "DB_HOST=\(.DB_HOST)",
      "DB_PORT=\(.DB_PORT)",
      "DB_USER=\(.DB_USER)",
      "DB_PASSWORD=\(.DB_PASSWORD)",
      "DB_NAME=\(.DB_NAME)",
      "PORT=3000"
    ' > "$ENV_FILE"

chmod 600 "$ENV_FILE"
chown root:root "$ENV_FILE"

# 7. Start the Flask container
docker rm -f "$CONTAINER_NAME" || true

docker run -d \
  --name "$CONTAINER_NAME" \
  --restart unless-stopped \
  --env-file "$ENV_FILE" \
  -p 127.0.0.1:3000:3000 \
  "$ECR_IMAGE"


# 8. Move the default NGINX server from port 80 to port 8080
python3 - <<'PY'
from pathlib import Path
import re

path = Path("/etc/nginx/nginx.conf")
lines = path.read_text().splitlines(keepends=True)

depth = 0
server_start = None
server_depth = None
changed = False

for i, line in enumerate(lines):
    content = line.split("#", 1)[0]

    if (
        server_start is None
        and depth == 1
        and re.match(r"\s*server\s*\{", content)
    ):
        server_start = i
        server_depth = depth

    if server_start is not None:
        updated = re.sub(
            r"(\blisten\s+)(\[::\]:)?80(?=\s*;)",
            lambda m: m.group(1) + (m.group(2) or "") + "8080",
            line
        )

        if updated != line:
            lines[i] = updated
            changed = True

    depth += content.count("{") - content.count("}")

    if server_start is not None and depth == server_depth:
        server_start = None
        server_depth = None

if not changed:
    raise SystemExit("ERROR: Default NGINX port 80 listener was not found.")

path.write_text("".join(lines))
PY

# 9. Configure NGINX as a reverse proxy
cat > /etc/nginx/conf.d/nti-app.conf <<'NGINX'
server {
    listen 80;
    server_name _;

    location / {
        proxy_pass http://127.0.0.1:3000;
        proxy_http_version 1.1;

        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $http_x_forwarded_proto;
    }
}
NGINX

# 10. Validate and start NGINX
nginx -t
systemctl enable --now nginx

echo "===== NTI application deployment completed ====="
