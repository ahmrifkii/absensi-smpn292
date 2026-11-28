#!/usr/bin/env bash
set -euo pipefail

# Build script Vercel untuk Flutter Web (Rp 0)
FLUTTER_VERSION="3.27.4"
FLUTTER_DIR="/tmp/flutter"

if [ ! -d "$FLUTTER_DIR" ]; then
  echo "Mengunduh Flutter SDK $FLUTTER_VERSION..."
  git clone --depth 1 --branch "$FLUTTER_VERSION" https://github.com/flutter/flutter.git "$FLUTTER_DIR"
fi

export PATH="$FLUTTER_DIR/bin:$PATH"
flutter config --enable-web --no-analytics

# Siapkan folder web/ secara otomatis apabila belum di-generate secara lokal
if [ ! -d "web" ]; then
  echo "Membuat kerangka Flutter Web (tanpa perlu install Flutter di laptop)..."
  flutter create . --platforms=web --project-name absensi_smpn292
fi

if [ -f "web/index.html" ]; then
  sed -i 's/<title>.*<\/title>/<title>Absensi SMP Negeri 292<\/title>/' web/index.html || true
fi
if [ -f "web/manifest.json" ]; then
  sed -i 's/#0175C2/#13382B/g' web/manifest.json || true
fi

flutter pub get

API_URL="${API_BASE_URL:-http://localhost:3000/api}"
APK_URL="${APK_DOWNLOAD_URL:-}"
echo "Membangun Flutter Web dengan API_BASE_URL=$API_URL"
flutter build web --release \
  --dart-define=API_BASE_URL="$API_URL" \
  --dart-define=APK_DOWNLOAD_URL="$APK_URL"
