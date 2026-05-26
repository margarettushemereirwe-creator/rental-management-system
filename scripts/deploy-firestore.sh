#!/usr/bin/env bash
# Deploy Firestore rules and indexes to the project in firebase.json.
set -e
cd "$(dirname "$0")/.."
if ! command -v firebase &>/dev/null; then
  echo "Firebase CLI not found. Install with: npm install -g firebase-tools"
  exit 1
fi
echo "Deploying Firestore (rules + indexes)..."
firebase deploy --only firestore
echo "Done."
