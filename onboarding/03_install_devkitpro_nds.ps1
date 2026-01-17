param(
    [string]$DevkitRoot = "C:\devkitPro"
)

Write-Host ("Checking devkitPro at " + $DevkitRoot)

if (-not (Test-Path $DevkitRoot)) {
    Write-Host "devkitPro not found." -ForegroundColor Yellow
    Write-Host "Run 01_build_devkitpro_installer.ps1 and install devkitPro first." -ForegroundColor Yellow
    Write-Host "Or use the official installer from https://devkitpro.org/wiki/Getting_Started" -ForegroundColor Yellow
    exit 1
}

$devkitArmPath = Join-Path $DevkitRoot "devkitARM"

$Env:DEVKITPRO = $DevkitRoot
$Env:DEVKITARM = $devkitArmPath
[Environment]::SetEnvironmentVariable("DEVKITPRO", $DevkitRoot, "User")
[Environment]::SetEnvironmentVariable("DEVKITARM", $devkitArmPath, "User")

Write-Host ("DEVKITPRO=" + $DevkitRoot) -ForegroundColor Green
Write-Host ("DEVKITARM=" + $devkitArmPath) -ForegroundColor Green

$bashCandidates = @(
    (Join-Path $DevkitRoot "msys2\usr\bin\bash.exe"),
    (Join-Path $DevkitRoot "msys\usr\bin\bash.exe")
)

$bashPath = $bashCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1

if (-not $bashPath) {
    $bashPath = Get-ChildItem -Path $DevkitRoot -Recurse -Filter "bash.exe" -ErrorAction SilentlyContinue |
        Select-Object -First 1 |
        ForEach-Object { $_.FullName }
}

if (-not $bashPath) {
    Write-Host "bash.exe not found under devkitPro. Check your installation." -ForegroundColor Red
    exit 1
}

Write-Host ("Using bash at " + $bashPath) -ForegroundColor Green
 
$updateCmd = "if command -v dkp-pacman >/dev/null 2>&1; then dkp-pacman -Syu --noconfirm; else pacman -Syu --noconfirm; fi"
$installCmd = "if command -v dkp-pacman >/dev/null 2>&1; then dkp-pacman -S --noconfirm nds-dev; else pacman -S --noconfirm nds-dev; fi"

Write-Host "Updating devkitPro packages (dkp-pacman -Syu)..." -ForegroundColor Cyan
& $bashPath -lc $updateCmd

if ($LASTEXITCODE -ne 0) {
    Write-Host "dkp-pacman -Syu failed. Please check from MSYS shell." -ForegroundColor Red
    exit $LASTEXITCODE
}

Write-Host "Installing nds-dev (devkitARM + libnds)..." -ForegroundColor Cyan
& $bashPath -lc $installCmd

if ($LASTEXITCODE -ne 0) {
    Write-Host "dkp-pacman -S nds-dev failed. Please check from MSYS shell." -ForegroundColor Red
    exit $LASTEXITCODE
}

Write-Host "devkitPRO / devkitARM (nds-dev) install finished." -ForegroundColor Green
