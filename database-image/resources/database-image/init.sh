#!/bin/bash
#
# (c) Copyright 2026 Swiss Post Ltd.
#

set -m -e

function initializeReplicationSlots() {
  echo "Initialize replication slots"

  # Ensure required env variables are present.
  [ -z "$REPLICATION_SLOT_NAMES" ] && { echo "REPLICATION_SLOT_NAMES is not set or empty"; exit 1; }
  [ -z "$REPLICATION_SLOT_NAME" ] && { echo "REPLICATION_SLOT_NAME is not set or empty"; exit 1; }
  [ -z "$REPLICATION_USERNAME" ] && { echo "REPLICATION_USERNAME is not set or empty"; exit 1; }
  [ -z "$REPLICATION_PASSWORD" ] && { echo "REPLICATION_PASSWORD is not set or empty"; exit 1; }

  # Ensure required volume/directory are present.
  [ -d "/var/lib/postgresql/data" ] || { echo "Directory '/var/lib/postgresql/data' does not exist, exiting."; exit 1; }
  [ -d "/var/lib/postgresql/backup" ] || { echo "Directory '/var/lib/postgresql/backup' does not exist, exiting."; exit 1; }

  echo "Check replication slots"

  local IFS=',' # Bash variable, stand for Internal Field Separator.
  found=false
  for slot_name in $REPLICATION_SLOT_NAMES; do
    if [ "$slot_name" == "$REPLICATION_SLOT_NAME" ]; then
      found=true
      break
    fi
  done

  if [ "$found" = false ]; then
    echo "$REPLICATION_SLOT_NAME is not in the list $REPLICATION_SLOT_NAMES."
    exit 1
  else
    echo "$REPLICATION_SLOT_NAME is in the list."
  fi

  echo "Create replication slots"

  RESULT=""
  for slot_name in $REPLICATION_SLOT_NAMES; do
      RESULT+="SELECT pg_create_physical_replication_slot('$slot_name');"
  done

  cat <<-EOF > /docker-entrypoint-initdb.d/30_create_replication_slot.sql
  BEGIN;

  SET LOCAL synchronous_commit TO OFF;

  $RESULT

  COMMIT;
EOF

  # Add replication user credential to connect to primary.
  echo "*:*:*:${REPLICATION_USERNAME}:${REPLICATION_PASSWORD}" > /var/lib/postgresql/.pgpass
  chmod 0600 /var/lib/postgresql/.pgpass
}

function initializeAsPrimary() {
  echo "Initialize as primary"

  # Ensure required env variables are present.
  [ -z "$REPLICATION_USERNAME" ] && { echo "REPLICATION_USERNAME is not set or empty"; exit 1; }
  [ -z "$REPLICATION_PASSWORD" ] && { echo "REPLICATION_PASSWORD is not set or empty"; exit 1; }
  [ -z "$REPLICATION_SUBNET" ] && { echo "REPLICATION_SUBNET is not set or empty"; exit 1; }
  TLS_ENABLED="${TLS_ENABLED:-false}"

  # Lazy Update of postgres configuration file just db creation.
  cat <<-EOF1 > "/docker-entrypoint-initdb.d/00_lazy_configuration_update.sh"
  mkdir -p ${PGDATA}/archivedir
  cat <<EOF >> ${PGDATA}/postgresql.conf
  # Replication settings
  wal_level=replica
  max_wal_senders=10
  max_replication_slots=10
  synchronous_commit=remote_apply
  synchronous_standby_names='*'
  hot_standby=on
  hot_standby_feedback=on

  # Archiving settings
  archive_mode=always
  archive_command='cp %p ${PGDATA}/archivedir/%f'
  archive_timeout=300
EOF

  if [ "${TLS_ENABLED,,}" = "true" ]; then
    cat <<EOF >> ${PGDATA}/postgresql.conf

  # TLS settings
  ssl = on
  ssl_cert_file = '/etc/postgresql/tls/server.crt'
  ssl_key_file  = '/etc/postgresql/tls/server.key'
  ssl_ca_file   = '/etc/postgresql/tls/ca.crt'
  ssl_min_protocol_version = 'TLSv1.3'
EOF
  fi
EOF1

  # Lazy Update of postgres configuration file just db creation.
  cat <<-'EOF' > "/docker-entrypoint-initdb.d/10_lazy_creation_of_access_file.sh"
  # Create postgres access control file

  echo "local all all scram-sha-256" > ${PGDATA}/pg_hba.conf
  if [ "${TLS_ENABLED,,}" = "true" ]; then
    echo "hostnossl all all 0.0.0.0/0 reject" >> ${PGDATA}/pg_hba.conf
    echo "hostnossl all all ::/0 reject" >> ${PGDATA}/pg_hba.conf
    echo "hostssl all all all scram-sha-256 clientcert=verify-ca" >> ${PGDATA}/pg_hba.conf
  else
    echo "host all all all scram-sha-256" >> ${PGDATA}/pg_hba.conf
  fi

  readarray -d : -t strarr < <(printf '%s' "${REPLICATION_SUBNET}")
  for (( n=0; n < ${#strarr[*]}; n++ ))
  do
    if [ "${TLS_ENABLED,,}" = "true" ]; then
      echo "hostssl replication ${REPLICATION_USERNAME} ${strarr[n]} scram-sha-256 clientcert=verify-ca" >> ${PGDATA}/pg_hba.conf
    else
      echo "host replication ${REPLICATION_USERNAME} ${strarr[n]} scram-sha-256" >> ${PGDATA}/pg_hba.conf
    fi
  done
EOF

  cat <<-EOF > "/docker-entrypoint-initdb.d/20_create_replication_user.sql"
      BEGIN;
      SET LOCAL synchronous_commit TO OFF;
      CREATE USER $REPLICATION_USERNAME WITH REPLICATION ENCRYPTED PASSWORD '$REPLICATION_PASSWORD';
      COMMIT;
EOF

  # Add the initialization script of the e-voting DB.
  mv /var/lib/postgresql/100_create_evoting_db.sh /docker-entrypoint-initdb.d/100_create_evoting_db.sh
}

function initializeAsSecondary() {
  echo "Initialize as secondary"

  # Ensure required env variables are present.
  [ -z "$REPLICATION_USERNAME" ] && { echo "REPLICATION_USERNAME is not set or empty"; exit 1; }
  [ -z "$REPLICATION_SUBNET" ] && { echo "REPLICATION_SUBNET is not set or empty"; exit 1; }
  [ -z "$REPLICATION_PRIMARY_HOST_NAME" ] && { echo "REPLICATION_PRIMARY_HOST_NAME is not set or empty"; exit 1; }
  [ -z "$REPLICATION_PRIMARY_HOST_PORT" ] && { echo "REPLICATION_PRIMARY_HOST_PORT is not set or empty"; exit 1; }
  TLS_ENABLED="${TLS_ENABLED:-false}"

  # Backup local postgresql data if any.
  if [ -f $PGDATA/postgresql.conf ]; then
    cp -r $PGDATA Rta-$(date +%Y%m%d%H%M%S)
  fi

  # Clean any existing local postgresql data.
  rm -rf $PGDATA/*

  # Set TLS option if it's enabled.
  if [ "${TLS_ENABLED,,}" = "true" ]; then
    TLS_OPTIONS="sslmode=verify-full \
                 sslrootcert=/etc/postgresql/tls/ca.crt \
                 sslcert=/etc/postgresql/tls/client.crt \
                 sslkey=/etc/postgresql/tls/client.key"
  else
    TLS_OPTIONS=""
  fi

  # Download postgresql data from the primary node.
  until pg_basebackup \
    --pgdata=$PGDATA \
    -R -X stream \
    --slot=${REPLICATION_SLOT_NAME} \
    --dbname=" \
      host=${REPLICATION_PRIMARY_HOST_NAME} \
      port=${REPLICATION_PRIMARY_HOST_PORT} \
      user=${REPLICATION_USERNAME} \
      ${TLS_OPTIONS}"
  do
    echo 'Waiting for primary to connect...'
    sleep 1s
  done
  echo 'Backup done.'

  # Disables WAL archiving for secondary members and marks as initialized before forced reboot by exit 0.
  if grep -Pq 'archive_mode=(on|always)' $PGDATA/postgresql.conf; then
    sed -i'' "s/archive_mode=.*$/archive_mode=off/" $PGDATA/postgresql.conf
    sed -i'' "s/archive_command=.*$/archive_command=''/" $PGDATA/postgresql.conf
    echo 'archive_mode and archive_command disabled.'
    touch /var/lib/postgresql/.initialized
    exit 0
  fi
}

function initializeAsStandalone() {
  echo "Initialize as standalone"

  # Add the initialization script of the e-voting DB
  mv /var/lib/postgresql/100_create_evoting_db.sh /docker-entrypoint-initdb.d/100_create_evoting_db.sh
}

# Main script
if [ ! -f /var/lib/postgresql/.initialized ]
then
  case "$MODE" in
    primary)
      initializeReplicationSlots
      initializeAsPrimary
      ;;
    secondary)
      initializeReplicationSlots
      initializeAsSecondary
      ;;
    standalone)
      initializeAsStandalone
      ;;
    maintenance)
      echo "No initialization in maintenance mode."
      ;;
    *)
      echo "The mode is either undefined or not valid for an initialization [mode=$MODE]."
      echo "Please set either to primary, secondary or standalone."
      exit 1
      ;;
  esac

  # Mark the initialization as done
  touch /var/lib/postgresql/.initialized
fi
