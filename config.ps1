
# Set to $true to run without the tray icon/GUI
$noTray = $false  

# Define paths relative to script location
$wgPath = "C:\Program Files\WireGuard\wireguard.exe"
$tunnelFolder = Join-Path -Path $PSScriptRoot -ChildPath "tunnel"
$tunnelPath = Join-Path -Path $tunnelFolder -ChildPath "mytunnel.conf"
$tunnelName = "mytunnel"

# the name of the network adapter to reset before starting the tunnel
$ifaceName = "Ethernet"

# developer options
$pauseAtEnd = $false