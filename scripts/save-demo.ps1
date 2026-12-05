$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$firebaseCmd = Join-Path $root "node_modules\.bin\firebase.cmd"
$emulatorData = Join-Path $root "firebase\emulator-data"

if (-not (Test-Path $firebaseCmd)) {
    throw "Firebase CLI not found: $firebaseCmd"
}

Write-Host "Saving ArtTaste Emulator data..." -ForegroundColor Cyan

& $firebaseCmd emulators:export `
    $emulatorData `
    --project demo-arttaste `
    --only auth,firestore `
    --force

if ($LASTEXITCODE -ne 0) {
    throw "Emulator export failed."
}

Write-Host ""
Write-Host "Saved to: $emulatorData" -ForegroundColor Green
Write-Host "This includes the current Auth users, profiles, artworks, artists and interactions."
