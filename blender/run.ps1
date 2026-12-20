# Runs the Blender pipeline on Windows without opening the Blender UI.
#   .\blender\run.ps1 -SelfTest                 # find Blender, print the version, test bpy/save/FBX export
#   .\blender\run.ps1 sproutling                # rebuild Sproutling (model, texture, rig, renders, FBX)
#   .\blender\run.ps1 orangehorns              # Sproutling's mutation for the player's head
#   .\blender\run.ps1 sproutling -Quick         # fast preview build (1024 texture, low render samples)
#   .\blender\run.ps1 sproutling -Blender "D:\SteamLibrary\steamapps\common\Blender\blender.exe"
# Blender runs with --factory-startup: your own preferences, add-ons and scenes are not loaded or changed.
param(
    [string]$Mutant = "",
    [string]$Blender = "",
    [switch]$Quick,
    [switch]$NoRender,
    [switch]$SelfTest
)
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot

function Find-Blender {
    if ($Blender -and (Test-Path $Blender)) { return $Blender }
    if ($env:BLENDER_EXE -and (Test-Path $env:BLENDER_EXE)) { return $env:BLENDER_EXE }
    $candidates = @()
    # Steam: main install + every library listed in libraryfolders.vdf (other drives too)
    $steam = (Get-ItemProperty -Path "HKCU:\Software\Valve\Steam" -Name SteamPath -ErrorAction SilentlyContinue).SteamPath
    if (-not $steam) { $steam = "C:\Program Files (x86)\Steam" }
    $libs = @($steam)
    $vdf = Join-Path $steam "steamapps\libraryfolders.vdf"
    if (Test-Path $vdf) {
        foreach ($m in [regex]::Matches((Get-Content $vdf -Raw), '"path"\s+"([^"]+)"')) {
            $libs += $m.Groups[1].Value -replace '\\\\', '\'
        }
    }
    # plain strings: Join-Path throws for a library on a drive that is not connected now
    foreach ($lib in $libs) { $candidates += "$($lib.TrimEnd('\'))\steamapps\common\Blender\blender.exe" }
    # Regular installer and PATH
    $candidates += Get-ChildItem "C:\Program Files\Blender Foundation\*\blender.exe" -ErrorAction SilentlyContinue | ForEach-Object FullName
    $cmd = Get-Command blender -ErrorAction SilentlyContinue
    if ($cmd) { $candidates += $cmd.Source }
    foreach ($c in $candidates) { if ($c -and (Test-Path -LiteralPath $c -ErrorAction SilentlyContinue)) { return $c } }
    throw "blender.exe not found. Pass -Blender <path> or set BLENDER_EXE."
}

$exe = Find-Blender
Write-Host "Blender: $exe"
& $exe --version | Select-Object -First 1

if ($SelfTest) {
    & $exe --background --factory-startup --python (Join-Path $PSScriptRoot "lib\selftest.py")
    exit $LASTEXITCODE
}
if (-not $Mutant) { Write-Host "Nothing to build. Usage: .\blender\run.ps1 <mutant> | -SelfTest"; exit 0 }

$script = Join-Path $PSScriptRoot "mutants\$Mutant\build.py"
if (-not (Test-Path $script)) { $script = Join-Path $PSScriptRoot "equipment\$Mutant\build.py" }  # e.g. orangehorns
if (-not (Test-Path $script)) { throw "No build script: $script" }
$extra = @()
if ($Quick) { $extra += "--quick" }
if ($NoRender) { $extra += "--no-render" }
& $exe --background --factory-startup --python $script -- @extra
exit $LASTEXITCODE
