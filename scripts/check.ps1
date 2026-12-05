# Runs the checks that must pass before moving to the next module.
# Usage: .\scripts\check.ps1

$ErrorActionPreference = "Stop"
$repoRoot = Split-Path -Parent $PSScriptRoot

& (Join-Path $PSScriptRoot "dev.ps1")

$service = Join-Path $repoRoot "services\recommendation"
Write-Host "`n== Recommendation service tests =="
Push-Location $service
try {
    & ".\.venv\Scripts\python.exe" -m pytest -q
    if ($LASTEXITCODE -ne 0) { throw "Python tests failed." }
}
finally {
    Pop-Location
}

$dataPython = Join-Path $repoRoot "data\.venv\Scripts\python.exe"
Write-Host "`n== Dataset tests =="
if (-not (Test-Path $dataPython)) {
    throw "Data virtual environment not found. Create it and install data/scripts/requirements.txt."
}
Push-Location $repoRoot
try {
    $env:PYTHONPATH = Join-Path $repoRoot "data\scripts"
    & $dataPython -m unittest discover -s data/tests -q
    if ($LASTEXITCODE -ne 0) { throw "Dataset tests failed." }
}
finally {
    Pop-Location
}

$app = Join-Path $repoRoot "app"
Write-Host "`n== Flutter analyze =="
Push-Location $app
try {
    flutter analyze
    if ($LASTEXITCODE -ne 0) { throw "Flutter analyze failed." }

    Write-Host "`n== Flutter tests =="
    flutter test
    if ($LASTEXITCODE -ne 0) { throw "Flutter tests failed." }
}
finally {
    Pop-Location
}

Write-Host "`nAll checks passed."
