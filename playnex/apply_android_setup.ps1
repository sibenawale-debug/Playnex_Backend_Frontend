# Run from the Flutter project root (the folder that contains pubspec.yaml)
# 1) AndroidManifest with internet, camera, cleartext (dev) and browser queries
Copy-Item .\android_setup\AndroidManifest.xml .\android\app\src\main\AndroidManifest.xml -Force
# 2) minSdk 23 (required by flutter_secure_storage / mobile_scanner)
$kts = ".\android\app\build.gradle.kts"
$gr  = ".\android\app\build.gradle"
if (Test-Path $kts) { (Get-Content $kts) -replace 'minSdk\s*=\s*flutter\.minSdkVersion','minSdk = 23' | Set-Content $kts }
if (Test-Path $gr)  { (Get-Content $gr)  -replace 'minSdkVersion\s+flutter\.minSdkVersion','minSdkVersion 23' | Set-Content $gr }
Write-Host "Android setup applied. Check that minSdk now says 23 in android\app\build.gradle(.kts)."
