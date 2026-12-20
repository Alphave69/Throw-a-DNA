# Asks Agent Bridge to stop: it finishes the current step, posts the report and exits within ~1 s when idle.
New-Item -ItemType File -Force -Path (Join-Path $PSScriptRoot "STOP") | Out-Null
Write-Host "STOP file created. Agent Bridge will stop. Start again: .\agent_bridge\start-bridge.ps1"
