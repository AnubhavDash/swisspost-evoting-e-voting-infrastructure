#
# (c) Copyright 2025 Swiss Post Ltd.
#

function Initialize-ReplicationSlots {
    Write-Output "Initialize replication slots"

    # Ensure required env variables are present
    if (-not $Env:REPLICATION_SLOT_NAMES) {
        throw "REPLICATION_SLOT_NAMES is not set or empty"
    }
    if (-not $Env:REPLICATION_SLOT_NAME) {
        throw "REPLICATION_SLOT_NAME is not set or empty"
    }

    # Ensure required volume/directory are present
    if (-not (Test-Path -Path "$Env:ProgramData\PostgreSQL\data")) {
        throw "Directory $Env:ProgramData\PostgreSQL\data does not exist, exiting."
    }
    if (-not (Test-Path -Path "$Env:ProgramData\PostgreSQL\backup")) {
        throw "Directory '$Env:ProgramData\PostgreSQL\backup' does not exist, exiting."
    }

    Write-Output "Check replication slots"

    $found = $false
    $slotNames = $Env:REPLICATION_SLOT_NAMES -split ','
    foreach ($slotName in $slotNames) {
        if ($slotName -eq $Env:REPLICATION_SLOT_NAME) {
            $found = $true
            break
        }
    }

    if (-not $found) {
        throw "$Env:REPLICATION_SLOT_NAME is not in the list $Env:REPLICATION_SLOT_NAMES."
    } else {
        Write-Output "$Env:REPLICATION_SLOT_NAME is in the list."
    }

    Write-Output "Create replication slots"

    $result = ""
    foreach ($slotName in $slotNames) {
        $result += "SELECT pg_create_physical_replication_slot('$slotName');"
    }

    $sqlContent = @"
BEGIN;

SET LOCAL synchronous_commit TO OFF;

$result

COMMIT;
"@
    $sqlContent | Out-File -FilePath "C:\docker-entrypoint-initdb.d\30_create_replication_slot.sql" -Encoding UTF8
}

function Initialize-AsPrimary {
    Write-Output "Initialize as primary"

    # Ensure required env variables are present
    if (-not $Env:REPLICATION_USERNAME) {
        throw "REPLICATION_USERNAME is not set or empty"
    }
    if (-not $Env:REPLICATION_PASSWORD) {
        throw "REPLICATION_PASSWORD is not set or empty"
    }
    if (-not $Env:REPLICATION_SUBNET) {
        throw "REPLICATION_SUBNET is not set or empty"
    }

    # Lazy Update of postgres configuration file just db creation
    $configUpdate = @"
New-Item -Path "$Env:PGDATA\archivedir" -ItemType Directory -Force | Out-Null
Add-Content -Path "$Env:PGDATA\postgresql.conf" -Value @'
# Replication settings
wal_level=replica
hot_standby=on
max_wal_senders=10
max_replication_slots=10
hot_standby_feedback=on
synchronous_commit=remote_apply
synchronous_standby_names='*'

# Archiving settings
archive_mode=always
archive_command='powershell -Command Copy-Item -Path %p -Destination "C:/ProgramData/PostgreSQL/data/%f"'
archive_timeout=600
restore_command='powershell -Command if (Test-Path "C:/ProgramData/PostgreSQL/data/%f") { Copy-Item -Path "C:/ProgramData/PostgreSQL/data/%f" -Destination %p }'
'@
"@
    $configUpdate | Out-File -FilePath "C:\docker-entrypoint-initdb.d\00_lazy_configuration_update.ps1"

    # Lazy Update of postgres configuration file just db creation
    $accessFileContent = @'
# Create postgres access control file
$strarr = $Env:REPLICATION_SUBNET -split ":"

foreach ($subnet in $strarr) {
    # TODO Check if we want md5 as security
    Add-Content -Path "$Env:PGDATA\pg_hba.conf" -Value "host replication $Env:REPLICATION_USERNAME $subnet md5"
}
'@
    $accessFileContent | Out-File -FilePath "C:\docker-entrypoint-initdb.d\10_lazy_creation_of_access_file.ps1"

    $sqlContent = @"
BEGIN;
SET LOCAL synchronous_commit TO OFF;
CREATE USER $Env:REPLICATION_USERNAME WITH REPLICATION ENCRYPTED PASSWORD '$Env:REPLICATION_PASSWORD';
COMMIT;
"@
    $sqlContent | Out-File -FilePath "C:\docker-entrypoint-initdb.d\20_create_replication_user.sql" -Encoding UTF8

    # Add the initialization script of the e-voting DB
    Copy-Item -Path "$Env:ProgramData\PostgreSQL\100_create_evoting_db.ps1" -Destination "C:\docker-entrypoint-initdb.d\100_create_evoting_db.ps1"
}

function Initialize-AsSecondary {
    Write-Output "Initialize as secondary"

    # Ensure required env variables are present
    if (-not $Env:REPLICATION_USERNAME) {
        throw "REPLICATION_USERNAME is not set or empty"
    }
    if (-not $Env:REPLICATION_PASSWORD) {
        throw "REPLICATION_PASSWORD is not set or empty"
    }
    if (-not $Env:REPLICATION_SUBNET) {
        throw "REPLICATION_SUBNET is not set or empty"
    }
    if (-not $Env:REPLICATION_PRIMARY_HOST_NAME) {
        throw "REPLICATION_PRIMARY_HOST_NAME is not set or empty"
    }
    if (-not $Env:REPLICATION_PRIMARY_HOST_PORT) {
        throw "REPLICATION_PRIMARY_HOST_PORT is not set or empty"
    }

    # Add replication user credential to connect to primary.
    $pgpassContent = "*:*:*:$( $Env:REPLICATION_USERNAME ):$( $Env:REPLICATION_PASSWORD )"
    $pgpassContent | Out-File -FilePath "$Env:ProgramData\PostgreSQL\pgpass.conf" -Encoding UTF8
    # The pgpass.conf file does not work on Windows. Use PGPASSWORD instead.
    $Env:PGPASSWORD = $Env:REPLICATION_PASSWORD

    # Backup local postgresql data if any
    if (Test-Path -Path "$Env:PGDATA\postgresql.conf") {
        Write-Host "Existing data found, creating backup."
        Copy-Item -Path $Env:PGDATA -Destination "Rta-$( Get-Date -Format 'yyyyMMddHHmmss' )" -Recurse
    }

    # Clean any existing local postgresql data
    Remove-Item -Path "$Env:PGDATA\*" -Recurse -Force

    # Download postgresql data from the primary node
    $ipv4Address = (Resolve-DnsName -Name "$Env:REPLICATION_PRIMARY_HOST_NAME" -Type A).IPAddress
    while ($true) {
        pg_basebackup -U $Env:REPLICATION_USERNAME --pgdata=$Env:PGDATA -R -X stream --slot=$Env:REPLICATION_SLOT_NAME --host="$ipv4Address" --port=$Env:REPLICATION_PRIMARY_HOST_PORT
        if ($LASTEXITCODE -eq 0) {
            break
        }
        Write-Output 'Waiting for primary to connect...'
        Start-Sleep -Seconds 1
    }

    Write-Output 'Backup done.'
    $Env:PGPASSWORD = ""
}

function Initialize-AsStandalone {
    Write-Output "Initialize as standalone"

    # Add the initialization script of the e-voting DB
    Copy-Item -Path "$Env:ProgramData\PostgreSQL\100_create_evoting_db.ps1" -Destination "C:\docker-entrypoint-initdb.d\100_create_evoting_db.ps1"
}

# Main script
if (-not (Test-Path -Path "$Env:ProgramData\PostgreSQL\.initialized")) {
    switch ($Env:MODE) {
        "primary" {
            Initialize-ReplicationSlots
            Initialize-AsPrimary
        }
        "secondary" {
            Initialize-ReplicationSlots
            Initialize-AsSecondary
        }
        "standalone" {
            Initialize-AsStandalone
        }
        "maintenance" {
            Write-Output "No initialization in maintenance mode."
        }
        default {
            Write-Output "The mode is either undefined or not valid for an initialization [mode=$Env:MODE]."
            Write-Output "Please set either to primary, secondary or standalone."
            exit 1
        }
    }

    # Mark the initialization as done
    New-Item -Path "$Env:ProgramData\PostgreSQL\.initialized" -ItemType File | Out-Null
}
