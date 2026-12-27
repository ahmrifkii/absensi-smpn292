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
  sed -i 's/<title>.*<\/title>/<title>MyAbsensi 292<\/title>/' web/index.html || true
fi
if [ -f "web/manifest.json" ]; then
  sed -i 's/#0175C2/#02457D/g' web/manifest.json || true
fi

flutter pub get

API_URL="${API_BASE_URL:-}"
APK_URL="${APK_DOWNLOAD_URL:-}"

if [ "${ALLOW_LOCAL_WEB_BUILD:-false}" != "true" ]; then
  case "$API_URL" in
    https://*) ;;
    *)
      echo "ERROR: API_BASE_URL wajib diisi dengan URL https:// untuk build web produksi (mis. https://absensi-smpn292-api.vercel.app/api)." >&2
      echo "Untuk uji lokal saja, jalankan dengan ALLOW_LOCAL_WEB_BUILD=true API_BASE_URL=http://localhost:3000/api" >&2
      exit 1
      ;;
  esac
  case "$API_URL" in
    *10.0.2.2*)
      echo "ERROR: API_BASE_URL tidak boleh memakai alamat emulator 10.0.2.2 pada build web." >&2
      exit 1
      ;;
  esac
elif [ -z "$API_URL" ]; then
  API_URL="http://localhost:3000/api"
fi

echo "Membangun Flutter Web dengan API_BASE_URL=$API_URL (DEMO_MODE=false, PREVIEW_MODE=false)"
flutter build web --release \
  --dart-define=API_BASE_URL="$API_URL" \
  --dart-define=APK_DOWNLOAD_URL="$APK_URL" \
  --dart-define=DEMO_MODE=false \
  --dart-define=PREVIEW_MODE=false
