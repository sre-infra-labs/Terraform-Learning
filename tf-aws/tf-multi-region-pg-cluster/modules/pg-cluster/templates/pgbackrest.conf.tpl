# STEP 6 - rendered by templatefile(), written to /etc/pgbackrest/pgbackrest.conf by bootstrap.sh.tpl.

[global]
repo1-type=s3
repo1-s3-bucket=${backup_bucket}
repo1-s3-region=${backup_region}
# TODO: repo1-s3-endpoint (floci) and repo1-s3-uri-style=path
# TODO: repo1-path, repo1-retention-full, process-max, log-level-console
# TODO: credentials come from the instance profile (no keys in this file)

[${cluster_name}]
pg1-path=/var/lib/postgresql/${pg_version}/main
# TODO: pg1-port=5432, pg1-user=postgres
