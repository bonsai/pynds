param(
    [string]$Version = "v3.0.3",
    [string]$DownloadUrl = "https://github.com/devkitPro/installer/archive/refs/tags/v3.0.3.tar.gz",
    [string]$WorkDir = "$PSScriptRoot\devkitPro-installer-src"
)

Write-Host "Building devkitPro installer..." -ForegroundColor Cyan

if (-not (Test-Path $WorkDir)) {
    New-Item -ItemType Directory -Path $WorkDir | Out-Null
}

$archivePath = Join-Path $WorkDir "installer-$Version.tar.gz"

Write-Host "Downloading source: $DownloadUrl" -ForegroundColor Cyan
Invoke-WebRequest -Uri $DownloadUrl -OutFile $archivePath

Write-Host "Extracting archive..." -ForegroundColor Cyan
tar -xzf $archivePath -C $WorkDir

$sourceDirs = Get-ChildItem -Path $WorkDir -Directory | Sort-Object LastWriteTime -Descending
if (-not $sourceDirs) {
    Write-Host "No directory was found after extraction." -ForegroundColor Red
    exit 1
}

$sourceDir = $sourceDirs[0].FullName
Write-Host "Source directory: $sourceDir" -ForegroundColor Green

$nsiFile = Get-ChildItem -Path $sourceDir -Recurse -Filter "*.nsi" | Select-Object -First 1
if (-not $nsiFile) {
    Write-Host "NSIS script (.nsi) was not found." -ForegroundColor Red
    exit 1
}

$nsiLines = Get-Content -Path $nsiFile.FullName
$patchedLines = $nsiLines | ForEach-Object {
    if ($_ -match '^\s*!include\s+"ReplaceInFile\.nsh"') {
        if ($_ -match '^\s*;') { $_ } else { ';' + $_ }
    } elseif ($_ -match '^\s*!insertmacro\s+_ReplaceInFile\b') {
        if ($_ -match '^\s*;') { $_ } else { ';' + $_ }
    } elseif ($_ -match '^\s*!include\s+"NTProfiles\.nsh"') {
        if ($_ -match '^\s*;') { $_ } else { ';' + $_ }
    } elseif ($_ -match 'ProfilesPath') {
        if ($_ -match '^\s*;') { $_ } else { ';' + $_ }
    } else {
        $_
    }
}
$patchedLines | Set-Content -Path $nsiFile.FullName -Encoding ascii

$makensis = Get-Command "makensis.exe" -ErrorAction SilentlyContinue
if (-not $makensis) {
    Write-Host "makensis.exe was not found. Please install NSIS and add it to PATH." -ForegroundColor Red
    Write-Host "NSIS download page: https://nsis.sourceforge.io/Download" -ForegroundColor Yellow
    Write-Host "After installing NSIS, run 01_build_devkitpro_installer.ps1 again." -ForegroundColor Yellow
    exit 1
}

Write-Host "Running makensis to build installer..." -ForegroundColor Cyan
Push-Location $nsiFile.DirectoryName
& $makensis.Path $nsiFile.Name
$buildExit = $LASTEXITCODE
Pop-Location

if ($buildExit -ne 0) {
    Write-Host "makensis exited with code $buildExit." -ForegroundColor Red
    exit $buildExit
}

$exe = Get-ChildItem -Path $nsiFile.DirectoryName -Filter "*.exe" | Sort-Object LastWriteTime -Descending | Select-Object -First 1

if ($exe) {
    Write-Host "Build completed: $($exe.FullName)" -ForegroundColor Green
    Write-Host "Run this installer manually to install devkitPro." -ForegroundColor Cyan
} else {
    Write-Host "Build seems to have succeeded, but no .exe was found." -ForegroundColor Yellow
}
