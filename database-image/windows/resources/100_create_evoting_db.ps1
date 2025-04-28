#
# (c) Copyright 2025 Swiss Post Ltd.
#

$DatabaseArray = if ($Env:TENANTS) {
    $Env:TENANTS -split " "
} else {
    @("it")
}
$TenantSchemaArray = if ($Env:TENANT_SCHEMAS) {
    $Env:TENANT_SCHEMAS -split " "
} else {
    @("voting_server", "control_component_1", "control_component_2", "control_component_3", "control_component_4", "voting_card_manager_iam", "voting_card_manager_app")
}
$SchemaArray = if ($Env:SCHEMAS) {
    $Env:SCHEMAS -split ","
} else {
    @()
}

function Create-Database {
    param (
        [string]$Database
    )
    Write-Host "  Creating database '$Database'"
    psql -v ON_ERROR_STOP=1 -U $Env:POSTGRES_USER -c "CREATE DATABASE $Database;"
}

function Create-UserAndSchemas {
    param (
        [string]$Database,
        [string]$Schema
    )
    $User = "${Database}_${Schema}"
    Write-Host "  Creating user '$User', schema '$Schema' in db '$Database'"
    psql -d $Database -v user=$User -v db_schema=$Schema -v ON_ERROR_STOP=1 -U $Env:POSTGRES_USER -c "CREATE USER $User WITH PASSWORD '$User'; CREATE SCHEMA $Schema AUTHORIZATION $User;"
}

foreach ($Database in $DatabaseArray) {
    Create-Database -Database $Database
    foreach ($Schema in $TenantSchemaArray) {
        Create-UserAndSchemas -Database $Database -Schema $Schema
    }
}

Create-Database -Database "shared"
foreach ($Schema in $SchemaArray) {
    Create-UserAndSchemas -Database "shared" -Schema $Schema
}

Write-Host "Multiple schemas created"
