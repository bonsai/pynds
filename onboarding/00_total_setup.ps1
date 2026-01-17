param(
    [string]$DevkitRoot = "C:\devkitPro",
    [string]$Version = "v3.0.3"
)

$ProjectRoot = Resolve-Path (Join-Path $PSScriptRoot "..")

Write-Host "=== NDS total setup started ===" -ForegroundColor Cyan

function Test-Makensis {
    $m = Get-Command "makensis.exe" -ErrorAction SilentlyContinue
    return $null -ne $m
}

function Test-NSISEnvironment {
    $m = Get-Command "makensis.exe" -ErrorAction SilentlyContinue
    if (-not $m) {
        Write-Host "makensis.exe is not in PATH." -ForegroundColor Yellow
        return $false
    }

    Write-Host "NSIS is available at $($m.Source)." -ForegroundColor Green

    $binDir = Split-Path $m.Source -Parent
    $rootDir = Split-Path $binDir -Parent
    $includeDir = Join-Path $rootDir "Include"
    $replaceFile = Join-Path $includeDir "ReplaceInFile.nsh"

    if (Test-Path $includeDir) {
        if (Test-Path $replaceFile) {
            Write-Host "ReplaceInFile.nsh was found: $replaceFile" -ForegroundColor Green
        } else {
            Write-Host "ReplaceInFile.nsh was not found under $includeDir" -ForegroundColor Yellow
            Write-Host "devkitPro installer build may fail without ReplaceInFile.nsh." -ForegroundColor Yellow
        }
    } else {
        Write-Host "NSIS Include directory was not found under $rootDir" -ForegroundColor Yellow
    }

    return $true
}

function Test-DevkitRoot {
    param([string]$Path)
    return (Test-Path $Path)
}

function Fix-DevkitProFstab {
    param([string]$DevkitRoot)

    $fstab = Join-Path $DevkitRoot "msys2\etc\fstab"
    if (-not (Test-Path $fstab)) {
        return
    }

    $text = [System.IO.File]::ReadAllText($fstab)
    if (-not ($text.Contains("#{DEVKITPRO}") -or $text.Contains("#{PROFILES_ROOT}"))) {
        return
    }

    $profilesRoot = Split-Path $Env:USERPROFILE -Parent
    $newText = $text.Replace("#{DEVKITPRO}", $DevkitRoot).Replace("#{PROFILES_ROOT}", $profilesRoot)
    [System.IO.File]::WriteAllText($fstab, $newText)
}

function Get-BashPath {
    param([string]$Root)
    $candidates = @(
        (Join-Path $Root "msys2\usr\bin\bash.exe"),
        (Join-Path $Root "msys\usr\bin\bash.exe")
    )
    $bash = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (-not $bash) {
        $bash = Get-ChildItem -Path $Root -Recurse -Filter "bash.exe" -ErrorAction SilentlyContinue |
            Select-Object -First 1 |
            ForEach-Object { $_.FullName }
    }
    return $bash
}

function Test-NdsDevInstalled {
    param([string]$Root)
    $bash = Get-BashPath -Root $Root
    if (-not $bash) {
        return $false
    }
    & $bash -lc "if command -v dkp-pacman >/dev/null 2>&1; then dkp-pacman -Qi nds-dev >/dev/null 2>&1; else pacman -Qi nds-dev >/dev/null 2>&1; fi"
    return ($LASTEXITCODE -eq 0)
}

function Test-ProjectGenerated {
    param([string]$ProjectRoot)
    $vcx = Get-ChildItem -Path $ProjectRoot -Filter "NDS_Python_Project.vcxproj" -ErrorAction SilentlyContinue
    $mainC = Get-ChildItem -Path $ProjectRoot -Filter "main.c" -Recurse -ErrorAction SilentlyContinue
    $mk = Get-ChildItem -Path $ProjectRoot -Filter "Makefile" -ErrorAction SilentlyContinue
    return ($vcx -and $mainC -and $mk)
}

if (-not (Test-Makensis)) {
    Write-Host "NSIS (makensis.exe) was not found. Trying automatic installation..." -ForegroundColor Yellow
    & "$PSScriptRoot\01_install_nsis.ps1"
    if (-not (Test-Makensis)) {
        Write-Host "NSIS (makensis.exe) is still not available." -ForegroundColor Red
        Write-Host "Please install NSIS from https://nsis.sourceforge.io/Download and ensure makensis.exe is in PATH." -ForegroundColor Yellow
        Write-Host "After installing NSIS, run 00_total_setup.ps1 again." -ForegroundColor Yellow
        exit 1
    }
}

Test-NSISEnvironment | Out-Null

if (-not (Test-DevkitRoot -Path $DevkitRoot)) {
    Write-Host "devkitPro was not found at $DevkitRoot. Building installer..." -ForegroundColor Yellow
    & "$PSScriptRoot\02_build_devkitpro_installer.ps1" -Version $Version
    Write-Host "After you install devkitPro to $DevkitRoot using the installer, run 00_total_setup.ps1 again." -ForegroundColor Yellow
    exit 0
}

Fix-DevkitProFstab -DevkitRoot $DevkitRoot

if (-not (Test-NdsDevInstalled -Root $DevkitRoot)) {
    Write-Host "nds-dev does not seem to be installed. Running installer step..." -ForegroundColor Cyan
    & "$PSScriptRoot\03_install_devkitpro_nds.ps1" -DevkitRoot $DevkitRoot
}
if (Test-NdsDevInstalled -Root $DevkitRoot) {
    Write-Host "nds-dev is installed." -ForegroundColor Green
}

if (-not (Test-ProjectGenerated -ProjectRoot $ProjectRoot)) {
    Write-Host "Generating NDS Hello World project..." -ForegroundColor Cyan
    Push-Location $ProjectRoot
    & "$PSScriptRoot\04_setup_vs_nds.ps1"
    Pop-Location
} else {
    Write-Host "NDS Hello World project already exists." -ForegroundColor Green
}

Write-Host "Trying make in the project root if available..." -ForegroundColor Cyan
& "$PSScriptRoot\05-make-hw-nds.ps1" -DevkitRoot $DevkitRoot -ProjectRoot $ProjectRoot

Write-Host "=== NDS total setup finished (or next manual steps were displayed) ===" -ForegroundColor Cyan

