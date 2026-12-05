$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
$firebaseCmd = Join-Path $root "node_modules\.bin\firebase.cmd"
$adb = Join-Path $root "tools\android-sdk\platform-tools\adb.exe"
$backendPython = Join-Path $root "services\recommendation\.venv\Scripts\python.exe"
$apk = Join-Path $root "app\build\app\outputs\flutter-apk\app-debug.apk"
$emulatorData = Join-Path $root "firebase\emulator-data"

function Test-Port([int]$Port) {
    return [bool](Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue)
}

function Wait-Port([int]$Port, [string]$Name) {
    for ($i = 0; $i -lt 90; $i++) {
        if (Test-Port $Port) { return }
        Start-Sleep -Milliseconds 1000
    }
    throw "$Name did not start on port $Port. Check the service window for errors."
}

Write-Host "Starting ArtTaste classroom demo..." -ForegroundColor Cyan

if (-not (Test-Path $firebaseCmd)) { throw "Firebase CLI not found: $firebaseCmd" }
if (-not (Test-Path $backendPython)) { throw "Backend Python not found: $backendPython" }
if (-not (Test-Path $adb)) { throw "ADB not found: $adb" }
if (-not (Test-Path $emulatorData)) {
    New-Item -ItemType Directory -Force -Path $emulatorData | Out-Null
}

if (-not (Test-Port 9099)) {
    Start-Process -FilePath $firebaseCmd `
        -ArgumentList @(
            "emulators:start",
            "--project", "demo-arttaste",
            "--only", "auth,firestore",
            "--import=.\emulator-data",
            "--export-on-exit=.\emulator-data"
        ) `
        -WorkingDirectory (Join-Path $root "firebase") `
        -WindowStyle Normal
    Write-Host "Firebase Auth/Firestore Emulators starting..."
} else {
    Write-Host "Auth Emulator already running; using existing process."
}

if (-not (Test-Port 8000)) {
    $env:ARTTASTE_ENVIRONMENT = "development"
    $env:ARTTASTE_FIREBASE_PROJECT_ID = "demo-arttaste"
    $env:ARTTASTE_FIREBASE_EMULATOR_MODE = "true"
    $env:ARTTASTE_FIREBASE_AUTH_EMULATOR_HOST = "127.0.0.1:9099"
    $env:ARTTASTE_FIRESTORE_EMULATOR_HOST = "127.0.0.1:8080"
    Start-Process -FilePath $backendPython `
        -ArgumentList @(
            "-m", "uvicorn", "app.main:app",
            "--host", "127.0.0.1",
            "--port", "8000"
        ) `
        -WorkingDirectory (Join-Path $root "services\recommendation") `
        -WindowStyle Normal
    Write-Host "FastAPI starting..."
} else {
    Write-Host "FastAPI already running; using existing process."
}

Wait-Port 9099 "Auth Emulator"
Wait-Port 8080 "Firestore Emulator"
Wait-Port 8000 "FastAPI"

Write-Host "Connecting phone through ADB..." -ForegroundColor Cyan
$adbTemp = Join-Path $root "tools\tmp\adb"
New-Item -ItemType Directory -Force -Path $adbTemp | Out-Null
$env:TEMP = $adbTemp
$env:TMP = $adbTemp
& $adb start-server | Out-Null
$adbDevices = (& $adb devices) -join "`n"
if ($adbDevices -match "unauthorized") {
    throw "Phone is connected but not authorized. Unlock it, tap 'Allow USB debugging', then run present.cmd again."
}
if ($adbDevices -match "offline") {
    throw "Phone is connected but ADB reports offline. Unlock the phone, toggle USB debugging off/on, reconnect the cable, and run present.cmd again."
}
$deviceCount = (($adbDevices -split "`n") | Select-String "`tdevice$").Count
if ($deviceCount -eq 0) {
    throw "No authorized Android device found. Unlock the phone, enable USB debugging, accept the authorization prompt, and reconnect the USB cable."
}

& $adb reverse tcp:9099 tcp:9099 | Out-Null
& $adb reverse tcp:8080 tcp:8080 | Out-Null
& $adb reverse tcp:8000 tcp:8000 | Out-Null

if (Test-Path $apk) {
    Write-Host "Installing latest debug APK..." -ForegroundColor Cyan
    & $adb install -r $apk | Out-Null
}

& $adb shell am force-stop com.arttaste.arttaste | Out-Null
& $adb shell am start -n com.arttaste.arttaste/.MainActivity | Out-Null

Write-Host ""
Write-Host "ArtTaste is ready." -ForegroundColor Green
Write-Host "Keep the Firebase and FastAPI windows open during the presentation."
Write-Host "The phone must stay connected by USB."
Write-Host ""
Write-Host "Verify before presenting: sign in, Discover loads, sponsored post appears."
