# STEP 6 - rendered by templatefile(). Terraform placeholders: ${...} / %{ if } / %{ for } directives.
# Shell/patroni variables must be escaped as $${...} if you use them here.
# Written to /etc/patroni/patroni.yml by bootstrap.sh.tpl.
#
# Mirrors roles/pg_cluster/templates/patroni.yml.j2 in playbook-install-pg-cluster-docker-etcd.
# bootstrap.dcs below is read by Patroni ONLY when the cluster is first initialised.
# After that, DCS changes go through `patronictl edit-config` (see README "Enable DR later").

scope: ${cluster_name}
namespace: /service
name: ${node_name}

restapi:
  listen: 0.0.0.0:8008
  connect_address: ${node_ip}:8008

etcd3:
  # etcd members of THIS cluster only (primary etcd or standby etcd, never mixed)
  hosts: ${etcd_hosts}
  protocol: http

tags:
  nofailover: ${nofailover}
  noloadbalance: false
  clonefrom: false
  nosync: ${nosync}

bootstrap:
  method: initdb
  dcs:
    ttl: 30
    loop_wait: 10
    retry_timeout: 10
    maximum_lag_on_failover: 1048576
    master_start_timeout: 300
    synchronous_mode: true
    synchronous_mode_strict: false
    synchronous_node_count: 1
    postgresql:
      use_pg_rewind: true
      use_slots: true
      parameters:
        # TODO: copy the parameter list from roles/pg_cluster/defaults/main.yml
        #       (postgresql_parameters) - at least wal_level, max_wal_senders,
        #       max_replication_slots, hot_standby, archive_mode, archive_command
        wal_level: replica
        max_wal_senders: 10
        max_replication_slots: 10
        archive_mode: "on"
        archive_command: "pgbackrest --stanza=${cluster_name} archive-push %p"
      pg_hba:
%{ for cidr in peer_cidrs ~}
        - host replication all ${cidr} scram-sha-256
        - host all all ${cidr} scram-sha-256
%{ endfor ~}
        - host replication all ${vpc_cidr} scram-sha-256
        - host all all ${vpc_cidr} scram-sha-256
        # TODO: laptop CIDR (ssh_allowed_cidr) for psql from your Mac
%{ if role == "standby" ~}
    # Standby cluster: follow the primary cluster through its stable endpoint
    standby_cluster:
      host: ${standby_host}
      port: 5432
      # NOTE: no primary_slot_name here at bootstrap. The slot is created on the PRIMARY
      #       when DR is enabled (README Step 12). Add `primary_slot_name: standby_cluster_slot`
      #       after the slot exists, or set it with patronictl edit-config.
%{ endif ~}

  initdb:
    - encoding: UTF8
    - locale: en_US.UTF-8
    - data-checksums

  users:
    postgres:
      password: "${db_superuser_password}"
      options:
        - createrole
        - createdb
    replicator:
      password: "${replication_password}"
      options:
        - replication

postgresql:
  listen: 0.0.0.0:5432
  connect_address: ${node_ip}:5432
  data_dir: /var/lib/postgresql/${pg_version}/main
  bin_dir: /usr/lib/postgresql/${pg_version}/bin
  pgpass: /var/lib/postgresql/.pgpass_patroni
  authentication:
    replication:
      username: replicator
      password: "${replication_password}"
    superuser:
      username: postgres
      password: "${db_superuser_password}"
  create_replica_methods:
    - basebackup
