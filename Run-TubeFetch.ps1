$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
Set-Location -LiteralPath $PSScriptRoot

function Test-PythonVersion {
    param([string] $Executable)
    try {
        $versionText = & $Executable -c "import sys; print('%d.%d' % sys.version_info[:2])" 2>$null
        if ($LASTEXITCODE -ne 0) { return $false }
        return ([version]$versionText -ge [version]'3.10')
    } catch {
        return $false
    }
}

$python = Join-Path $env:LOCALAPPDATA 'TubeFetch\runtime\Python314\python.exe'
$systemPython = Get-Command python.exe -ErrorAction SilentlyContinue
if ($systemPython -and $systemPython.Source -notlike '*\WindowsApps\*' -and (Test-PythonVersion $systemPython.Source)) {
    $python = $systemPython.Source
}

if (-not (Test-Path -LiteralPath $python) -or -not (Test-PythonVersion $python)) {
    $pythonVersion = '3.14.11'
    $installerName = "python-$pythonVersion-amd64.exe"
    $installerUrl = "https://www.python.org/ftp/python/$pythonVersion/$installerName"
    $installerPath = Join-Path $env:TEMP $installerName
    $pythonDirectory = Split-Path -Parent $python

    Write-Host "Python 3.10 or newer was not found. Downloading official Python $pythonVersion for this user..."
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -UseBasicParsing -Uri $installerUrl -OutFile $installerPath

    $expectedHash = '6151191bc5710e215e92edd214056313415330105e563c8028b78054539dabae'
    $actualHash = (Get-FileHash -LiteralPath $installerPath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actualHash -ne $expectedHash) {
        Remove-Item -LiteralPath $installerPath -Force -ErrorAction SilentlyContinue
        throw 'The Python installer checksum did not match. Delete the downloaded file and try again.'
    }

    New-Item -ItemType Directory -Force -Path $pythonDirectory | Out-Null
    $installArgs = @(
        '/quiet', 'InstallAllUsers=0', 'PrependPath=0', 'Include_launcher=0',
        'Include_pip=1', 'Include_test=0', 'Include_doc=0', 'Shortcuts=0',
        "TargetDir=`"$pythonDirectory`""
    )
    $installer = Start-Process -FilePath $installerPath -ArgumentList $installArgs -Wait -PassThru
    Remove-Item -LiteralPath $installerPath -Force -ErrorAction SilentlyContinue
    if ($installer.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $python)) {
        throw "Python installation failed (exit code $($installer.ExitCode)). Check that your account can write under $env:LOCALAPPDATA."
    }
}

$venvPython = Join-Path $PSScriptRoot '.venv\Scripts\python.exe'
if (-not (Test-PythonVersion $venvPython)) {
    if (Test-Path -LiteralPath (Join-Path $PSScriptRoot '.venv')) {
        Remove-Item -LiteralPath (Join-Path $PSScriptRoot '.venv') -Recurse -Force
    }
    Write-Host 'Creating TubeFetch environment...'
    & $python -m venv (Join-Path $PSScriptRoot '.venv')
    if ($LASTEXITCODE -ne 0) { throw 'Could not create the virtual environment.' }
}

Write-Host 'Checking/installing TubeFetch packages (the first run needs an internet connection)...'
& $venvPython -m pip install --disable-pip-version-check -r (Join-Path $PSScriptRoot 'requirements.txt')
if ($LASTEXITCODE -ne 0) { throw 'Package installation failed. Check your internet connection and run this command again.' }

Write-Host 'Starting TubeFetch...'
& $venvPython -m app
exit $LASTEXITCODE
