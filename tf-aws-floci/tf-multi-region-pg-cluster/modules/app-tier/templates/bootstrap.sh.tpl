#!/bin/bash
# STEP 7b - EC2 user_data for a Node.js app node, rendered by templatefile().
# Shell variables must be written as $${VAR} so Terraform does not render them.
set -euxo pipefail

APP_NAME="${app_name}"
APP_PORT="${app_port}"

# TODO 1: install Node.js LTS (apt nodejs/npm, or nvm) - outbound goes through the NAT gateway
#         via the device-0 (public) default route.

# TODO 2: create /opt/app and /etc/app. Put your app there (server.js, package.json, npm ci).
#         The app must read DB_* from the environment and listen on $${APP_PORT}.
#         Health endpoint: GET /health -> 200 (used by the ALB target group).

# TODO 3: write the env file (rendered from app.env.tpl), owner root, mode 600
# cat > /etc/app/app.env <<'APP_ENV_EOF'
# ${app_env}
# APP_ENV_EOF
# chmod 600 /etc/app/app.env

# TODO 4: systemd unit /etc/systemd/system/$${APP_NAME}.service
#         ExecStart=/usr/bin/node /opt/app/server.js
#         EnvironmentFile=/etc/app/app.env
#         Restart=always
#         then: systemctl daemon-reload && systemctl enable --now $${APP_NAME}

# NOTE on two ENIs: keep the default route on the device-0 (public) ENI. The DB writer NLB sits in
# the private subnet, and its /24 route is connected through the device-1 ENI, so DB traffic leaves
# through the private interface automatically. Check with `ip route` after boot.

echo "app bootstrap finished on $${APP_NAME} (port $${APP_PORT})"
