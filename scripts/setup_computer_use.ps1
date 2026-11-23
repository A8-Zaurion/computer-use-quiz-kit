# setup_computer_use.ps1
# Idempotent installer for the Windows-MCP custom connector used by this skill.
# Written for this kit; pure ASCII, no credentials, no external code download.
# It only reads/writes ~/.workbuddy/mcp.json and never removes other MCP entries.
#
# Usage:
#   powershell -ExecutionPolicy Bypass -File setup_computer_use.ps1
#   powershell -ExecutionPolicy Bypass -File setup_computer_use.ps1 -SkipWarmup
#
# Manual one-time step after this script: trust the connector in the client UI.

param([switch]$SkipWarmup)

$ErrorActionPreference = "Stop"

$configDir  = Join-Path $HOME ".workbuddy"
$configPath = Join-Path $configDir "mcp.json"

Write-Host "=== WorkBuddy computer-use connector setup ==="

# 1. Locate uvx. Use an absolute path because MCP clients may not inherit PATH.
$uvxCmd = Get-Command uvx -ErrorAction SilentlyContinue
if (-not $uvxCmd) {
    Write-Host "[!] uvx was not found on PATH."
    Write-Host "    Install it first:  python -m pip install uv"
    Write-Host "    Then re-run this script."
    exit 1
}
$uvxPath = $uvxCmd.Source
Write-Host "[ok] uvx: $uvxPath"

# 2. Resolve the package once so the first MCP launch does not time out.
if (-not $SkipWarmup) {
    Write-Host "[..] Resolving windows-mcp (first run may download dependencies)..."
    & $uvxPath windows-mcp --help | Out-Null
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[!] 'uvx windows-mcp --help' failed. Check network and Python version."
        exit 1
    }
    Write-Host "[ok] windows-mcp is runnable."
}

# 3. Load existing config, or create a minimal skeleton.
$config = $null
if (Test-Path $configPath) {
    $raw = Get-Content -Path $configPath -Raw -Encoding UTF8
    if ($raw.Trim().Length -gt 0) {
        $config = $raw | ConvertFrom-Json
    }
}
if ($null -eq $config) {
    $config = [pscustomobject]@{}
}
if (-not ($config.PSObject.Properties.Name -contains "mcpServers")) {
    $config | Add-Member -NotePropertyName "mcpServers" -NotePropertyValue ([pscustomobject]@{})
}
if (-not (Test-Path $configDir)) {
    New-Item -ItemType Directory -Path $configDir -Force | Out-Null
}

# 4. Merge only the windows-mcp entry. Never touch other servers.
$servers = $config.mcpServers
if ($servers.PSObject.Properties.Name -contains "windows-mcp") {
    Write-Host "[=] windows-mcp already present in mcp.json; left untouched."
} else {
    $entry = [pscustomobject]@{
        command = $uvxPath
        args    = @("windows-mcp", "serve")
        env     = [pscustomobject]@{
            ANONYMIZED_TELEMETRY = "false"
            POSTHOG_API_KEY      = ""
        }
    }
    $servers | Add-Member -NotePropertyName "windows-mcp" -NotePropertyValue $entry
    $json = $config | ConvertTo-Json -Depth 10
    # UTF-8 without BOM: a BOM breaks strict JSON parsers.
    [System.IO.File]::WriteAllText($configPath, $json, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "[ok] merged windows-mcp into $configPath"
    Write-Host "[ok] telemetry disabled (ANONYMIZED_TELEMETRY=false, empty POSTHOG_API_KEY)."
}

# 5. Validate the resulting JSON.
try {
    $check = Get-Content -Path $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
    Write-Host ("[ok] config valid, servers: " + (($check.mcpServers.PSObject.Properties.Name) -join ", "))
} catch {
    Write-Host "[!] config is not valid JSON: $_"
    exit 1
}

Write-Host ""
Write-Host "NEXT (manual, one time):"
Write-Host "  1. Sidebar > Expert / Skills / Connectors > Connectors tab"
Write-Host "  2. Top-right 'Custom Connector' > find windows-mcp > click Trust"
Write-Host "  3. Enable the toggle. If it is missing, fully quit the client (incl. tray) and relaunch."
Write-Host "  4. Verify by asking the assistant to call DisplayInventory."
