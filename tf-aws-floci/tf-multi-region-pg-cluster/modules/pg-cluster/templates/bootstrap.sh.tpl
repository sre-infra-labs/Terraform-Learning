#!/bin/bash
# STEP 6 - EC2 user_data, rendered by templatefile().
# Shell variables must be written as $${VAR} so Terraform does not try to render them.
set -euxo pipefail

NODE_NAME="${node_name}"
NODE_IP="${node_ip}"
ROLE="${role}"
PG_VERSION="${pg_version}"

# TODO 1: install packages: postgresql-$${PG_VERSION}, etcd, patroni (pip or apt), pgbackrest
#         (confirm the AMI package source is reachable from a private subnet)

# TODO 2: write etcd env file (ETCD_NAME, ETCD_INITIAL_CLUSTER="${etcd_initial}",
#         ETCD_LISTEN_PEER_URLS / ETCD_LISTEN_CLIENT_URLS / ETCD_INITIAL_ADVERTISE_PEER_URLS)
#         and enable etcd systemd service

# TODO 3: write patroni config from template
# cat > /etc/patroni/patroni.yml <<'PATRONI_EOF'
# ${patroni_yml}
# PATRONI_EOF

# TODO 4: write pgbackrest config from template
# cat > /etc/pgbackrest/pgbackrest.conf <<'PGBR_EOF'
# ${pgbackrest_conf}
# PGBR_EOF

# TODO 5: create data dirs with correct owner (postgres:postgres), set permissions

# TODO 6: enable and start patroni (it starts postgres). Check with patronictl list.

echo "bootstrap finished on $${NODE_NAME} ($${ROLE}, $${NODE_IP})"
