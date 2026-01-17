param(
    [string]$DevkitRoot = "C:\devkitPro",
    [string]$ProjectRoot
)

if (-not $ProjectRoot) {
    $ProjectRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
}

if (-not (Test-Path $ProjectRoot)) {
    Write-Host ("Project root not found: " + $ProjectRoot) -ForegroundColor Red
    exit 1
}

$root = $Env:DEVKITPRO
if (-not $root) {
    $root = $DevkitRoot
}

if (-not (Test-Path $root)) {
    Write-Host ("devkitPro root not found: " + $root) -ForegroundColor Red
    exit 1
}

$devkitArmPath = Join-Path $root "devkitARM"

$devkitProForMsys = $root.Replace("\", "/")
$devkitArmForMsys = $devkitArmPath.Replace("\", "/")

$Env:DEVKITPRO = $devkitProForMsys
$Env:DEVKITARM = $devkitArmForMsys
[Environment]::SetEnvironmentVariable("DEVKITPRO", $root, "User")
[Environment]::SetEnvironmentVariable("DEVKITARM", $devkitArmPath, "User")

Write-Host ("DEVKITPRO=" + $Env:DEVKITPRO) -ForegroundColor Green
Write-Host ("DEVKITARM=" + $Env:DEVKITARM) -ForegroundColor Green

$devkitArmBin = Join-Path $devkitArmPath "bin"
if (Test-Path $devkitArmBin) {
    if ($Env:Path -notlike "*" + $devkitArmBin + "*") {
        $Env:Path = $devkitArmBin + ";" + $Env:Path
    }

    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    if ($userPath -and $userPath -notlike "*" + $devkitArmBin + "*") {
        [Environment]::SetEnvironmentVariable("Path", $devkitArmBin + ";" + $userPath, "User")
    }
}

function Get-MakeDir {
    param([string]$Root)
    $candidates = @(
        (Join-Path $Root "msys2\usr\bin"),
        (Join-Path $Root "msys\usr\bin")
    )
    foreach ($c in $candidates) {
        $m = Join-Path $c "make.exe"
        if (Test-Path $m) {
            return $c
        }
    }
    $found = Get-ChildItem -Path $Root -Recurse -Filter "make.exe" -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($found) {
        return $found.DirectoryName
    }
    return $null
}

$makeDir = Get-MakeDir -Root $root

if (-not $makeDir) {
    Write-Host "make.exe not found under devkitPro. Check your installation." -ForegroundColor Red
    exit 1
}

Write-Host ("Using make from " + $makeDir) -ForegroundColor Green

if ($Env:Path -notlike "*" + $makeDir + "*") {
    $Env:Path = $makeDir + ";" + $Env:Path
}

$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if ($userPath -and $userPath -notlike "*" + $makeDir + "*") {
    [Environment]::SetEnvironmentVariable("Path", $makeDir + ";" + $userPath, "User")
}

Push-Location $ProjectRoot

Write-Host "Running make to build hw.nds..." -ForegroundColor Cyan
make

if ($LASTEXITCODE -ne 0) {
    Write-Host ("make failed with exit code " + $LASTEXITCODE) -ForegroundColor Red
    Pop-Location
    exit $LASTEXITCODE
}

$nds = Get-ChildItem -Path $ProjectRoot -Filter "hw.nds" -Recurse -ErrorAction SilentlyContinue |
    Select-Object -First 1

if ($nds) {
    Write-Host ("Build succeeded. Found hw.nds at " + $nds.FullName) -ForegroundColor Green
} else {
    Write-Host "Build succeeded, but hw.nds was not found. Check your Makefile and output directories." -ForegroundColor Yellow
}

Pop-Location

