$ErrorActionPreference = "Stop"

Write-Host "=== Smart Home Android APK Builder ===" -ForegroundColor Cyan

if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) {
    Write-Host "Flutter SDK was not found. Install Flutter and Android Studio first." -ForegroundColor Red
    Write-Host "https://docs.flutter.dev/get-started/install/windows"
    exit 1
}

$backendIp = Read-Host "Enter the IP address of the PC running backend (e.g. 192.168.1.50)"
if ([string]::IsNullOrWhiteSpace($backendIp)) {
    Write-Host "Backend IP is required." -ForegroundColor Red
    exit 1
}
$baseUrl = "http://${backendIp}:3000"

if (-not (Test-Path ".\android")) {
    Write-Host "Generating native Android project files..."
    flutter create --platforms=android --org com.smarthome.iot --project-name smart_home_iot .
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

$manifest = ".\android\app\src\main\AndroidManifest.xml"
if (-not (Test-Path $manifest)) {
    Write-Host "AndroidManifest.xml was not generated." -ForegroundColor Red
    exit 1
}
$xml = Get-Content $manifest -Raw
if ($xml -notmatch 'android.permission.INTERNET') {
    $xml = $xml -replace '(<manifest[^>]*>)', '$1' + "`r`n    <uses-permission android:name=`"android.permission.INTERNET`" />"
}
if ($xml -match '<application[^>]*') {
    if ($xml -notmatch 'android:usesCleartextTraffic=') {
        $xml = $xml -replace '<application', '<application android:usesCleartextTraffic="true"'
    }
    $xml = $xml -replace 'android:label="[^"]*"', 'android:label="Smart Home IoT"'
}
Set-Content -Path $manifest -Value $xml -Encoding UTF8

flutter pub get
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

flutter build apk --debug --dart-define="API_BASE_URL=$baseUrl" --dart-define="SOCKET_URL=$baseUrl"
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$apk = ".\build\app\outputs\flutter-apk\app-debug.apk"
if (Test-Path $apk) {
    Copy-Item $apk ".\SmartHome-IoT-debug.apk" -Force
    Write-Host ""
    Write-Host "APK created: $(Resolve-Path .\SmartHome-IoT-debug.apk)" -ForegroundColor Green
    Write-Host "Copy SmartHome-IoT-debug.apk to your Android phone and install it."
} else {
    Write-Host "Build finished but APK was not found at the expected path." -ForegroundColor Yellow
}
