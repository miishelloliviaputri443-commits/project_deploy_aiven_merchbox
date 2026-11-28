$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

if (-not (Test-Path -LiteralPath '.\pubspec.yaml')) {
    throw 'pubspec.yaml tidak ditemukan. Jalankan skrip ini dari dalam folder flutter_app.'
}

flutter pub get
flutter run -d chrome
