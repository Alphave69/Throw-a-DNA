# Starts Agent Bridge in this window. Stop: .\agent_bridge\stop-bridge.ps1 (from another window) or Ctrl+C.
#   .\agent_bridge\start-bridge.ps1          # poll forever
#   .\agent_bridge\start-bridge.ps1 -Once    # one cycle, then exit
param([switch]$Once)
$ErrorActionPreference = "Stop"
$stop = Join-Path $PSScriptRoot "STOP"
if (Test-Path $stop) { Remove-Item $stop }
$py = Get-Command py -ErrorAction SilentlyContinue
if (-not $py) { $py = Get-Command python -ErrorAction SilentlyContinue }
if (-not $py) { throw "Python not found. Install Python 3.10+ from python.org" }
$pyArgs = @((Join-Path $PSScriptRoot "bridge.py"), "run")
if ($Once) { $pyArgs += "--once" }
& $py.Source @pyArgs
exit $LASTEXITCODE
