#!/bin/bash
#
# (c) Copyright 2025 Swiss Post Ltd.
#
set -e
set -u

declare -a DatabaseArray=(${TENANTS})
declare -a TenantSchemaArray=(${TENANT_SCHEMAS})
declare -a SchemaArray=(${SCHEMAS})

declare -A USER_PASSWORDS
USER_FILE="/etc/pg-users/users.txt"

if [[ ! -f "$USER_FILE" ]]; then
  echo "User file not found: $USER_FILE"
  exit 1
fi

while IFS='=' read -r user pass; do
  [[ -z "$user" || -z "$pass" ]] && continue
  USER_PASSWORDS["$user"]="$pass"
done < "$USER_FILE"

function create_database() {
  local database=$1
  echo "  Creating database '$database'"
  psql -v db_name="$database" --set=ON_ERROR_STOP=1 --username "$POSTGRES_USER" <<-EOSQL
    CREATE DATABASE :db_name;
EOSQL
}

function create_user_and_schemas() {
  local database=$1
  local schema=$2
  local user="${database}_${schema}"
  local password="${USER_PASSWORDS[$user]:-}"

  if [[ -z "$password" ]]; then
    echo "No password found for user ‘$user’ - skip"
    return
  fi

  echo "  Creating user '$user', schema '$schema' in db '$database'"

  psql -d "$database" -v user="$user" -v pass="$password" -v db_schema="$schema" --set=ON_ERROR_STOP=1 --username "$POSTGRES_USER" <<-EOSQL
    CREATE USER :user WITH PASSWORD :'pass';
    CREATE SCHEMA :db_schema AUTHORIZATION :user;
EOSQL
}

for database in "${DatabaseArray[@]}"; do
  create_database "$database"
  for schema in "${TenantSchemaArray[@]}"; do
    create_user_and_schemas "$database" "$schema"
  done
done

create_database "shared"
for schema in "${SchemaArray[@]}"; do
  create_user_and_schemas "shared" "$schema"
done

echo "Multiple schemas created"
