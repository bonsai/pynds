Write-Host "Checking NSIS (makensis.exe)..." -ForegroundColor Cyan

function Install-NSISFromSourceWithVS {
    $srcRoot = Join-Path $PSScriptRoot "nsis-src"
    if (-not (Test-Path $srcRoot)) {
        New-Item -ItemType Directory -Path $srcRoot | Out-Null
    }

    $archivePath = Join-Path $srcRoot "nsis-3.11-src.zip"
    $srcUrl = "https://sourceforge.net/projects/nsis/files/NSIS%203/3.11/nsis-3.11-src.zip/download"

    if (-not (Test-Path $archivePath)) {
        Write-Host "Downloading NSIS source archive from $srcUrl ..." -ForegroundColor Cyan
        try {
            Invoke-WebRequest -Uri $srcUrl -OutFile $archivePath
        } catch {
            Write-Host "Failed to download NSIS source archive: $($_.Exception.Message)" -ForegroundColor Red
            return
        }
    }

    Write-Host "Extracting NSIS source archive..." -ForegroundColor Cyan
    try {
        Expand-Archive -Path $archivePath -DestinationPath $srcRoot -Force
    } catch {
        Write-Host "Failed to extract NSIS source archive: $($_.Exception.Message)" -ForegroundColor Red
        return
    }

    $solution = Get-ChildItem -Path $srcRoot -Recurse -Filter "NSIS.sln" -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $solution) {
        Write-Host "NSIS.sln was not found in extracted source." -ForegroundColor Red
        return
    }

    $vswherePath = Join-Path ${Env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"
    if (-not (Test-Path $vswherePath)) {
        Write-Host "vswhere.exe was not found. Visual Studio installation could not be located." -ForegroundColor Yellow
        return
    }

    $vsInfoJson = & $vswherePath -latest -requires Microsoft.Component.MSBuild -format json
    if (-not $vsInfoJson) {
        Write-Host "No suitable Visual Studio installation found for building NSIS." -ForegroundColor Yellow
        return
    }

    $vsInfo = $vsInfoJson | ConvertFrom-Json
    $vsInstallPath = $vsInfo[0].installationPath
    if (-not $vsInstallPath) {
        Write-Host "Visual Studio installation path could not be determined." -ForegroundColor Yellow
        return
    }

    $msbuildCandidates = @(
        (Join-Path $vsInstallPath "MSBuild\Current\Bin\MSBuild.exe"),
        (Join-Path $vsInstallPath "MSBuild\15.0\Bin\MSBuild.exe")
    )
    $msbuild = $msbuildCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1

    if (-not $msbuild) {
        Write-Host "MSBuild.exe was not found under Visual Studio installation." -ForegroundColor Yellow
        return
    }

    Write-Host "Building NSIS from source with MSBuild..." -ForegroundColor Cyan
    Push-Location $solution.DirectoryName
    & $msbuild $solution.FullName /p:Configuration=Release /m
    $buildExit = $LASTEXITCODE
    Pop-Location

    if ($buildExit -ne 0) {
        Write-Host "MSBuild exited with code $buildExit when building NSIS." -ForegroundColor Red
        return
    }

    $makensis = Get-ChildItem -Path $srcRoot -Recurse -Filter "makensis.exe" -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not $makensis) {
        Write-Host "makensis.exe was not found after building NSIS from source." -ForegroundColor Red
        return
    }

    $binDir = $makensis.DirectoryName
    if ($Env:Path -notlike "*" + $binDir + "*") {
        $Env:Path = $binDir + ";" + $Env:Path
    }
    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    if ($userPath -and $userPath -notlike "*" + $binDir + "*") {
        [Environment]::SetEnvironmentVariable("Path", $binDir + ";" + $userPath, "User")
    }
}

$existing = Get-Command "makensis.exe" -ErrorAction SilentlyContinue
if ($existing) {
    Write-Host "NSIS is already installed at $($existing.Source)." -ForegroundColor Green
    exit 0
}

$winget = Get-Command "winget" -ErrorAction SilentlyContinue
$choco = Get-Command "choco" -ErrorAction SilentlyContinue

$installed = $false

if ($winget) {
    Write-Host "Trying to install NSIS via winget..." -ForegroundColor Cyan
    & $winget.Path install --id NSIS.NSIS -e --silent
    if ($LASTEXITCODE -eq 0) {
        $installed = $true
    } else {
        Write-Host "winget installation of NSIS failed with exit code $LASTEXITCODE." -ForegroundColor Yellow
    }
} else {
    Write-Host "winget was not found." -ForegroundColor Yellow
}

if (-not $installed -and $choco) {
    Write-Host "Trying to install NSIS via Chocolatey..." -ForegroundColor Cyan
    & $choco.Path install nsis -y
    if ($LASTEXITCODE -eq 0) {
        $installed = $true
    } else {
        Write-Host "Chocolatey installation of NSIS failed with exit code $LASTEXITCODE." -ForegroundColor Yellow
    }
} elseif (-not $installed -and -not $choco) {
    Write-Host "Chocolatey (choco) was not found." -ForegroundColor Yellow
}

if (-not $installed) {
    $downloadDir = Join-Path $PSScriptRoot "nsis-installer"
    if (-not (Test-Path $downloadDir)) {
        New-Item -ItemType Directory -Path $downloadDir | Out-Null
    }

    $installerPath = Join-Path $downloadDir "nsis-setup-latest.exe"
    $nsisUrl = "https://sourceforge.net/projects/nsis/files/latest/download"

    Write-Host "Automatic NSIS installation via package managers was not possible." -ForegroundColor Yellow
    Write-Host "Trying to download NSIS installer directly from $nsisUrl ..." -ForegroundColor Cyan

    $downloadSucceeded = $false

    try {
        Invoke-WebRequest -Uri $nsisUrl -OutFile $installerPath
        Write-Host "Downloaded NSIS installer to: $installerPath" -ForegroundColor Green
        $downloadSucceeded = $true
    } catch {
        Write-Host "Failed to download NSIS installer from $nsisUrl." -ForegroundColor Red
    }

    if ($downloadSucceeded) {
        Write-Host "Running NSIS installer silently with elevation (if required)..." -ForegroundColor Cyan
        try {
            Start-Process -FilePath $installerPath -ArgumentList "/S" -Verb RunAs -Wait
        } catch {
            Write-Host "Failed to start NSIS installer: $($_.Exception.Message)" -ForegroundColor Red
            if ($_.Exception.Message -like "*corrupted and unreadable*") {
                if (Test-Path $installerPath) {
                    Remove-Item -Path $installerPath -ErrorAction SilentlyContinue
                }
            }
        }
    }
}

$check = Get-Command "makensis.exe" -ErrorAction SilentlyContinue
if (-not $check) {
    $nsisRoots = @(
        (Join-Path $Env:ProgramFiles "NSIS"),
        (Join-Path ${Env:ProgramFiles(x86)} "NSIS")
    ) | Where-Object { $_ -and (Test-Path $_) }

    $makensisPath = $null
    foreach ($root in $nsisRoots) {
        $candidate = Join-Path (Join-Path $root "Bin") "makensis.exe"
        if (Test-Path $candidate) {
            $makensisPath = $candidate
            break
        }
    }

    if ($makensisPath) {
        $binDir = Split-Path $makensisPath -Parent
        if ($Env:Path -notlike "*" + $binDir + "*") {
            $Env:Path = $binDir + ";" + $Env:Path
        }
        $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
        if ($userPath -and $userPath -notlike "*" + $binDir + "*") {
            [Environment]::SetEnvironmentVariable("Path", $binDir + ";" + $userPath, "User")
        }
        $check = Get-Command "makensis.exe" -ErrorAction SilentlyContinue
    }
}

if (-not $check) {
    Write-Host "Trying to build NSIS from source using Visual Studio..." -ForegroundColor Cyan
    Install-NSISFromSourceWithVS
    $check = Get-Command "makensis.exe" -ErrorAction SilentlyContinue
}

if ($check) {
    Write-Host "NSIS installation completed. makensis.exe is available at $($check.Source)." -ForegroundColor Green
    exit 0
} else {
    Write-Host "NSIS installation could not be completed automatically." -ForegroundColor Red
    Write-Host "Please install NSIS manually from https://nsis.sourceforge.io/Download and ensure makensis.exe is in PATH." -ForegroundColor Yellow
    exit 1
}

