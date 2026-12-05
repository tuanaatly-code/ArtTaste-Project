param(
    [Parameter(Mandatory = $true)]
    [string]$ApiBaseUrl
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$app = Join-Path $root "app"

if ($ApiBaseUrl -match 'localhost|127\.0\.0\.1|10\.0\.2\.2|0\.0\.0\.0') {
    throw "ApiBaseUrl must be a public HTTPS endpoint, not a local address."
}

if ($ApiBaseUrl -notmatch '^https://') {
    throw "Use an HTTPS API endpoint for a remote release build."
}

$flutter = Join-Path $root "tools\flutter\bin\flutter.bat"
& $flutter build apk `
    --release `
    --dart-define=APP_ENV=production `
    --dart-define=USE_FIREBASE_EMULATOR=false `
    --dart-define=API_BASE_URL=$ApiBaseUrl `
    --dart-define=RECOMMENDATION_TIMEOUT_SECONDS=90

"REMOTE_APK=$app\build\app\outputs\flutter-apk\app-release.apk"
