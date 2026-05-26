# Deploy Firestore rules and indexes to the project in firebase.json.
$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot\..

$firebase = Get-Command firebase -ErrorAction SilentlyContinue
if (-not $firebase) {
  Write-Host "Firebase CLI not found. Install with: npm install -g firebase-tools"
  exit 1
}

Write-Host "Deploying Firestore (rules + indexes)..."
firebase deploy --only firestore
Write-Host "Done."
