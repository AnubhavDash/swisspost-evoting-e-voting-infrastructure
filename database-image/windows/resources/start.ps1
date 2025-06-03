#
# (c) Copyright 2025 Swiss Post Ltd.
#

# Main script

try {
    # Run the initialization of the DB (will be done once)
    & .\init.ps1
} catch {
    Write-Output "Initialization script failed: $_"
    exit 1
}

# Start the server according to the mode
switch -regex ($env:MODE) {
    "primary|secondary|standalone" {
        Write-Output "Start as $env:MODE"
        Write-Output "run the command 'postgres $Args'"
        & "$Env:ProgramFiles\docker-entrypoint.ps1" postgres @Args
    }
    "maintenance" {
        while ($true) {
            Start-Sleep -Seconds 1
        }
    }
    default {
        Write-Output "The mode is either undefined or not valid to start the server [mode=$env:MODE]."
        Write-Output "Please set either to primary, secondary, standalone or maintenance."
        exit 1
    }
}
