param(
    [switch]$Offline
)

$ErrorActionPreference = 'Stop'

$InfraRoot = Split-Path -Parent $PSScriptRoot
$DevRoot = Split-Path -Parent (Split-Path -Parent $InfraRoot)
$WorkbenchRoot = Join-Path $DevRoot 'code\train-workbench'
$VenvDir = Join-Path $WorkbenchRoot '.venv'
$LockFile = Join-Path $PSScriptRoot 'requirements-train.lock.txt'

Write-Host '=== 1. Checking Global Python Runtime (ts / sanjia) ==='
& python -c "import sys, aiohttp, numpy, PIL, onnxruntime; print('Global Python OK:', sys.version.split()[0], 'numpy=' + numpy.__version__, 'ort=' + onnxruntime.__version__)"
if ($LASTEXITCODE -ne 0) {
    throw 'Global Python runtime check failed. Expected Python 3.14+ with aiohttp, numpy, pillow, onnxruntime.'
}

Write-Host '=== 2. Checking uv and Python 3.12 ==='
$uvCmd = Get-Command uv -ErrorAction SilentlyContinue
if (-not $uvCmd) {
    throw 'uv is not installed or not in PATH.'
}

if (-not (Test-Path $WorkbenchRoot)) {
    New-Item -ItemType Directory -Force -Path $WorkbenchRoot | Out-Null
}

Write-Host "Creating/updating venv at $VenvDir (Python 3.12)..."
& uv venv $VenvDir --python 3.12 --allow-existing
if ($LASTEXITCODE -ne 0) {
    throw 'uv venv failed.'
}

$VenvPy = Join-Path $VenvDir 'Scripts\python.exe'
$InstallArgs = @('pip', 'install', '--python', $VenvPy, '-r', $LockFile)
if ($Offline) {
    $InstallArgs = @('pip', 'install', '--offline', '--python', $VenvPy, '-r', $LockFile)
}
& uv @InstallArgs
if ($LASTEXITCODE -ne 0) {
    throw 'uv pip install failed for train-workbench lockfile.'
}

Write-Host '=== 3. Verifying train-workbench .venv ==='
& $VenvPy -c "import sys, torch, onnx, onnxruntime, onnxscript, numpy, PIL, aiohttp; print('Train Venv OK:', sys.version.split()[0], 'torch=' + torch.__version__, 'ort=' + onnxruntime.__version__)"
if ($LASTEXITCODE -ne 0) {
    throw 'train-workbench .venv import verification failed.'
}

Write-Host 'All environments verified successfully.'
