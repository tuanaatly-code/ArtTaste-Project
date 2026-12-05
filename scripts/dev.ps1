# Sets ArtTaste local tool paths for the current PowerShell session only.
# Usage: .\scripts\dev.ps1

$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$flutterRoot = Join-Path $repoRoot "tools\flutter"
$androidHome = Join-Path $repoRoot "tools\android-sdk"
$configHome = Join-Path $repoRoot "tools\config"
$npmCache = Join-Path $repoRoot "tools\npm-cache"
$appData = Join-Path $repoRoot "tools\appdata\Roaming"
$pubCache = Join-Path $repoRoot "tools\pub-cache"
$tempDir = Join-Path $repoRoot "tools\tmp\user"
$gradleHome = Join-Path $repoRoot "tools\gradle"
$uvCache = Join-Path $repoRoot "tools\uv-cache"

New-Item -ItemType Directory -Force -Path $configHome, $npmCache, $appData, $pubCache, $tempDir, $gradleHome, $uvCache | Out-Null

if (-not (Test-Path (Join-Path $flutterRoot "bin\flutter.bat"))) {
    Write-Warning "Flutter SDK not found at $flutterRoot. Phase 0 setup is incomplete."
}

if (-not (Test-Path $androidHome)) {
    Write-Warning "Android SDK not found at $androidHome. Phase 0 setup is incomplete."
}

$env:FLUTTER_ROOT = $flutterRoot
$env:ANDROID_HOME = $androidHome
$env:ANDROID_SDK_ROOT = $androidHome
$env:XDG_CONFIG_HOME = $configHome
$env:npm_config_cache = $npmCache
$env:APPDATA = $appData
$env:PUB_CACHE = $pubCache
$env:TEMP = $tempDir
$env:TMP = $tempDir
$env:GRADLE_USER_HOME = $gradleHome
$env:UV_CACHE_DIR = $uvCache
$env:Path = "$flutterRoot\bin;$androidHome\platform-tools;$androidHome\cmdline-tools\latest\bin;$androidHome\build-tools\36.0.0;$env:Path"

Write-Host "ArtTaste development shell"
Write-Host "  Repo:        $repoRoot"
Write-Host "  Flutter:     $flutterRoot"
Write-Host "  Android SDK: $androidHome"
Write-Host ""
Write-Host "Try: flutter doctor -v"
