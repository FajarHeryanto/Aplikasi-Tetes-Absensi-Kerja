#!/bin/bash
# Memasang kode Tetes ke project Flutter.
# Pakai: bash pasang.sh            (project di ~/develop/tetes)
#        bash pasang.sh /lokasi/project
set -euo pipefail
SRC="$(cd "$(dirname "$0")" && pwd)"
APP="${1:-$HOME/develop/tetes}"
PLIST="$APP/ios/Runner/Info.plist"
BUDDY="${PLISTBUDDY:-/usr/libexec/PlistBuddy}"

if [ ! -f "$APP/pubspec.yaml" ] || [ ! -f "$PLIST" ]; then
  echo "Project Flutter tidak ditemukan di: $APP"
  echo "Jalankan lagi dengan lokasinya, misalnya: bash pasang.sh ~/develop/tetes"
  exit 1
fi
if ! grep -q '^name: tetes' "$APP/pubspec.yaml"; then
  echo "Nama project di $APP bukan 'tetes', jadi pemasangan dihentikan."
  exit 1
fi
command -v flutter >/dev/null || { echo "Perintah flutter tidak ditemukan. Tutup dan buka lagi Terminal."; exit 1; }

BACKUP="$APP-cadangan-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP"
cp -R "$APP/lib" "$APP/pubspec.yaml" "$PLIST" "$BACKUP/"
if [ -f "$APP/README.md" ]; then cp "$APP/README.md" "$BACKUP/"; fi
[ -d "$APP/test" ] && cp -R "$APP/test" "$BACKUP/"
# Tes bawaan memeriksa aplikasi contoh yang sudah diganti.
if grep -qs 'Counter increments' "$APP/test/widget_test.dart"; then rm "$APP/test/widget_test.dart"; fi

echo "1/4 Menyalin kode"
mkdir -p "$APP/lib" "$APP/shaders" "$APP/test"
cp -R "$SRC/lib/." "$APP/lib/"
cp -R "$SRC/shaders/." "$APP/shaders/"
cp -R "$SRC/test/." "$APP/test/"
cp "$SRC/README.md" "$APP/README.md"

echo "2/4 Mendaftarkan animasi"
if ! grep -q 'shaders/gloo.frag' "$APP/pubspec.yaml"; then
  perl -0pi -e 's/^(  uses-material-design: true)[ \t]*$/$1\n  shaders:\n    - shaders\/gloo.frag/m' "$APP/pubspec.yaml"
fi
grep -q 'shaders/gloo.frag' "$APP/pubspec.yaml" || { echo "pubspec.yaml tidak bisa diubah otomatis. Kirim isinya ke Claude."; exit 1; }

echo "3/4 Menambahkan izin kamera, lokasi, dan foto"
izin() {
  "$BUDDY" -c "Set :$1 $2" "$PLIST" 2>/dev/null || "$BUDDY" -c "Add :$1 string $2" "$PLIST"
}
izin NSCameraUsageDescription "Tetes memakai kamera untuk selfie saat check-in."
izin NSLocationWhenInUseUsageDescription "Tetes memeriksa lokasi hanya saat kamu check-in dan check-out."
izin NSPhotoLibraryUsageDescription "Tetes membuka foto untuk melampirkan surat izin."
"$BUDDY" -c "Set :CFBundleDisplayName Tetes" "$PLIST" 2>/dev/null || true

echo "4/4 Mengunduh paket"
cd "$APP"
flutter pub add material_ui geolocator image_picker path_provider shared_preferences

echo
echo "Selesai. Cadangan kode lama ada di: $BACKUP"
echo "Langkah berikutnya:"
echo "  cd \"$APP\""
echo "  flutter test"
echo "  flutter run"
