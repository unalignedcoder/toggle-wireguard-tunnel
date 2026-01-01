<#
.SYNOPSIS
    Wireguard Toggle Script for Windows
.DESCRIPTION
    A modern PowerShell script to toggle WireGuard VPN connections on Windows.
    It checks the current status of a specified WireGuard tunnel and either starts or stops it.
.NOTES
    First release: January 2026
#>

# Check for Admin rights and self-elevate if needed
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "This script requires administrative privileges. Requesting elevation..." -ForegroundColor Yellow
    Start-Process powershell.exe "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit
}

# ==== Script version ====
$scriptVersion = "1.0.09"

# ============= Separate config file, for privacy ==============

$ConfigPath = Join-Path $PSScriptRoot "config.ps1"
if (-not (Test-Path $ConfigPath)) {
    Write-Host "Configuration file not found at $ConfigPath. Please create it based on the provided template." -ForegroundColor Red
    exit 1
}
. $ConfigPath

# ============= Script Execution ============================

# Ensure variables are clean
$tunnelName = $tunnelName.Trim()
# Using a literal string for the service name prefix to avoid variable interpolation issues
$serviceName = "WireGuardTunnel`$$tunnelName"

# Filter all services to find a match by Name or DisplayName
$service = Get-Service | Where-Object { $_.Name -eq $serviceName -or $_.DisplayName -eq "WireGuard Tunnel: $tunnelName" }

Write-Host "=== WireGuard Toggle Script v$scriptVersion ===" -ForegroundColor White

# Check for 'Running' or 'StartPending' to avoid trying to start a tunnel that is already initializing
if ($service -and ($service.Status -eq 'Running' -or $service.Status -eq 'StartPending')) {

    try {
        # TOGGLE OFF: The service is active, so we shut everything down
        Write-Host "WireGuard is active ($($service.Status)). Toggling it OFF..." -ForegroundColor Cyan
        
        # Attempt to uninstall tunnel service
        & $wgPath /uninstalltunnelservice $tunnelName
        
        # Wait for the service to be fully removed to prevent "ghost" adapters
        $timeout = 10
        while ((Get-Service | Where-Object { $_.Name -eq $serviceName }) -and ($timeout -gt 0)) {
            Start-Sleep -Seconds 1
            $timeout--
        }

        # Kill the GUI/Tray process if it is running
        Stop-Process -Name "wireguard" -Force -ErrorAction SilentlyContinue
        Write-Host "WireGuard has been toggled OFF." -ForegroundColor Green
        if ($pauseAtEnd) { pause }
    }
    catch {
        Write-Host "Failed to stop WireGuard: $($_.Exception.Message)" -ForegroundColor Red
    }

} else {

    try {
        # TOGGLE ON: The service is not running, so we start a fresh connection
        Write-Host "WireGuard is not running. Resetting network and starting tunnel..." -ForegroundColor Cyan

        # Cleanup any existing "Ghost" services before starting to prevent duplicates
        # Matches WireGuardTunnel$tunnel1, WireGuardTunnel$tunnel2, etc.
        $ghosts = Get-Service | Where-Object { $_.Name -like "WireGuardTunnel`$$tunnelName*" -and $_.Name -ne $serviceName }
        foreach ($g in $ghosts) {
            Write-Host "Removing ghost service: $($g.Name)" -ForegroundColor Gray
            & sc.exe stop $g.Name | Out-Null
            & sc.exe delete $g.Name | Out-Null
        }

        # Resetting the Network Adapter
        Write-Host "Resetting $ifaceName..." -ForegroundColor Gray
        Disable-NetAdapter -Name $ifaceName -Confirm:$false -ErrorAction Stop
        Start-Sleep -Seconds 5
        Enable-NetAdapter -Name $ifaceName -Confirm:$false -ErrorAction Stop
        Start-Sleep -Seconds 5

        Write-Host "Starting WireGuard tunnel from $tunnelPath..." -ForegroundColor White
        
        # Install tunnel service
        & $wgPath /installtunnelservice $tunnelPath
        
        # Check if user wants the tray icon
        if (-not $noTray) {
            Start-Process $wgPath
            Write-Host "WireGuard has been toggled ON (with GUI)." -ForegroundColor Green
        } else {
            Write-Host "WireGuard has been toggled ON (no GUI)." -ForegroundColor Green
        }

        Write-Host "All Done." -ForegroundColor Green
        if ($pauseAtEnd) { pause }
    }
    catch {
        Write-Host "Error during Toggle ON: $($_.Exception.Message)" -ForegroundColor Red
        Write-Host "Ensuring $ifaceName is re-enabled..." -ForegroundColor Yellow
        Enable-NetAdapter -Name $ifaceName -Confirm:$false -ErrorAction SilentlyContinue
        if ($pauseAtEnd) { pause }
    }
}