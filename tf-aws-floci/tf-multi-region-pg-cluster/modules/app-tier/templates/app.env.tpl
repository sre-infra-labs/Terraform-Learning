# STEP 7b - rendered by templatefile(), written to /etc/app/app.env (chmod 600) by bootstrap.sh.tpl.
# The Node.js app reads these with systemd EnvironmentFile=.
#
# Lab note: the DB password is in user_data, which is visible to anyone with ec2:DescribeInstanceAttribute.
# Production: fetch it from SSM Parameter Store / Secrets Manager at boot instead.

PORT=${app_port}
DB_HOST=${db_host}          # writer NLB (the VIP): always points at the Patroni leader
DB_PORT=${db_port}
DB_NAME=${db_name}
DB_USER=${db_user}
DB_PASSWORD=${db_password}
