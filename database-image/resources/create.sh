#!/bin/bash

#
# (c) Copyright 2024 Swiss Post Ltd.
#
set -e
set -u

declare -a DatabaseArray=(${TENANTS:-"it"})
declare -a TenantSchemaArray=(${TENANT_SCHEMAS:-"voting_server" "control_component_1" "control_component_2" "control_component_3" "control_component_4" "voting_card_manager_iam" "voting_card_manager_app"})
declare -a SchemaArray=(${SCHEMAS:-})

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
  echo "  Creating user '$user', schema '$schema' in db '$database'"
	psql -d "$database" -v user="$user" -v db_schema="$schema" --set=ON_ERROR_STOP=1 --username "$POSTGRES_USER" <<-EOSQL
	    CREATE USER :user WITH PASSWORD :'user';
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

pg_isready
pg_ctl -D "$PGDATA" -m fast -w stop
pg_ctl -D "$PGDATA" \
            -o "-c listen_addresses='localhost'" \
            -w start
