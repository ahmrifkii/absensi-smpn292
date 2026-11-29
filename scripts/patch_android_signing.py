#!/usr/bin/env python3
"""
Mengganti penandatanganan APK release dari kunci DEBUG (bawaan `flutter create`, berbeda di setiap
runner CI sehingga APK tidak bisa di-update di atas versi sebelumnya) menjadi keystore rilis milik
sekolah. Keystore & sandi dibaca dari environment variable (GitHub Secrets), tidak ditulis ke file.

Dijalankan dari folder app/. Gagal KERAS (exit 1) bila pola tidak ditemukan, supaya tidak diam-diam
merilis APK bertanda tangan debug.
"""
import os
import re
import sys

GRADLE_FILES = ["android/app/build.gradle", "android/app/build.gradle.kts"]

GROOVY_BLOCK = """    signingConfigs {
        release {
            storeFile file(System.getenv("KEYSTORE_PATH"))
            storePassword System.getenv("KEYSTORE_PASSWORD")
            keyAlias System.getenv("KEY_ALIAS")
            keyPassword System.getenv("KEY_PASSWORD")
        }
    }

"""

KTS_BLOCK = """    signingConfigs {
        create("release") {
            storeFile = file(System.getenv("KEYSTORE_PATH"))
            storePassword = System.getenv("KEYSTORE_PASSWORD")
            keyAlias = System.getenv("KEY_ALIAS")
            keyPassword = System.getenv("KEY_PASSWORD")
        }
    }

"""


def patch(path: str) -> bool:
    text = open(path, encoding="utf-8").read()
    if "KEYSTORE_PATH" in text:
        return True  # sudah dipatch
    is_kts = path.endswith(".kts")

    # 1. sisipkan blok signingConfigs tepat sebelum buildTypes {
    m = re.search(r"^(\s*)buildTypes\s*\{", text, re.M)
    if not m:
        return False
    block = KTS_BLOCK if is_kts else GROOVY_BLOCK
    text = text[: m.start()] + block + text[m.start():]

    # 2. arahkan build release ke kunci rilis
    if is_kts:
        text, n = re.subn(
            r'signingConfig\s*=\s*signingConfigs\.(?:getByName\("debug"\)|debug)',
            'signingConfig = signingConfigs.getByName("release")',
            text,
        )
    else:
        text, n = re.subn(
            r"signingConfig\s*=?\s*signingConfigs\.debug",
            "signingConfig signingConfigs.release",
            text,
        )
    if n == 0:
        return False

    open(path, "w", encoding="utf-8").write(text)
    return True


def main() -> int:
    for var in ("KEYSTORE_PATH", "KEYSTORE_PASSWORD", "KEY_ALIAS", "KEY_PASSWORD"):
        if not os.environ.get(var):
            print(f"ERROR: environment variable {var} belum diisi.", file=sys.stderr)
            return 1
    for path in GRADLE_FILES:
        if os.path.exists(path):
            if patch(path):
                print(f"OK: {path} dipatch untuk signing rilis.")
                return 0
            print(f"ERROR: pola signingConfig/buildTypes tidak ditemukan di {path}.", file=sys.stderr)
            return 1
    print("ERROR: build.gradle(.kts) tidak ditemukan. Jalankan dari folder app/.", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
