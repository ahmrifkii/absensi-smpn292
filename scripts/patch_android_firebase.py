#!/usr/bin/env python3
"""
Patch proyek Android (baik Groovy .gradle maupun Kotlin DSL .kts) untuk:
1. compileSdk 35 & minSdk 23 (wajib untuk firebase_messaging v15 & flutter_local_notifications v18)
2. Core library desugaring Java 8+ (wajib untuk flutter_local_notifications v18)
3. Default notification channel 'myabsensi_urgent' di AndroidManifest.xml
4. Plugin com.google.gms.google-services bila android/app/google-services.json tersedia

Dijalankan dari folder app/.
"""
import os
import re
import sys

APP_GRADLE_FILES = ["android/app/build.gradle", "android/app/build.gradle.kts"]
SETTINGS_GRADLE_FILES = ["android/settings.gradle", "android/settings.gradle.kts"]
GOOGLE_SERVICES_JSON = "android/app/google-services.json"
MANIFEST_PATH = "android/app/src/main/AndroidManifest.xml"
DESUGAR_DEP = "com.android.tools:desugar_jdk_libs:2.0.4"
GMS_VERSION = "4.4.2"


def patch_manifest() -> None:
    if not os.path.exists(MANIFEST_PATH):
        print(f"WARNING: {MANIFEST_PATH} tidak ditemukan.")
        return
    with open(MANIFEST_PATH, "r", encoding="utf-8") as f:
        xml = f.read()

    meta_name = "com.google.firebase.messaging.default_notification_channel_id"
    if meta_name not in xml:
        snippet = (
            f'        <meta-data\n'
            f'            android:name="{meta_name}"\n'
            f'            android:value="myabsensi_urgent" />\n'
        )
        xml = xml.replace("</application>", snippet + "    </application>", 1)

    with open(MANIFEST_PATH, "w", encoding="utf-8") as f:
        f.write(xml)
    print("OK: AndroidManifest.xml default FCM channel myabsensi_urgent terpasang.")


def patch_settings_gradle(has_google_services: bool) -> None:
    if not has_google_services:
        return
    for path in SETTINGS_GRADLE_FILES:
        if not os.path.exists(path):
            continue
        with open(path, "r", encoding="utf-8") as f:
            text = f.read()
        if "com.google.gms.google-services" in text:
            print(f"OK: {path} sudah memiliki plugin google-services.")
            return

        is_kts = path.endswith(".kts")
        plugin_line = (
            f'    id("com.google.gms.google-services") version "{GMS_VERSION}" apply false\n'
            if is_kts
            else f'    id "com.google.gms.google-services" version "{GMS_VERSION}" apply false\n'
        )
        # Sisipkan di dalam blok plugins { ... }
        m = re.search(r"plugins\s*\{", text)
        if m:
            idx = text.find("}", m.end())
            if idx != -1:
                text = text[:idx] + plugin_line + text[idx:]
                with open(path, "w", encoding="utf-8") as f:
                    f.write(text)
                print(f"OK: plugin google-services ditambahkan ke {path}.")
                return
        print(f"WARNING: blok plugins tidak ditemukan di {path}.")


def patch_app_gradle(has_google_services: bool) -> bool:
    for path in APP_GRADLE_FILES:
        if not os.path.exists(path):
            continue
        is_kts = path.endswith(".kts")
        with open(path, "r", encoding="utf-8") as f:
            text = f.read()

        # 1. compileSdk -> 35
        if is_kts:
            text = re.sub(r"compileSdk\s*=\s*[^\n]+", "compileSdk = 35", text, count=1)
            text = re.sub(r"minSdk\s*=\s*[^\n]+", "minSdk = 23", text, count=1)
        else:
            text = re.sub(r"compileSdk(?:Version)?\s+[^\n]+", "compileSdk 35", text, count=1)
            text = re.sub(r"minSdk(?:Version)?\s+[^\n]+", "minSdkVersion 23", text, count=1)

        # 2. Core library desugaring
        if "coreLibraryDesugaringEnabled" not in text and "isCoreLibraryDesugaringEnabled" not in text:
            desugar_line = (
                "        isCoreLibraryDesugaringEnabled = true\n"
                if is_kts
                else "        coreLibraryDesugaringEnabled true\n"
            )
            m = re.search(r"compileOptions\s*\{", text)
            if m:
                text = text[: m.end()] + "\n" + desugar_line + text[m.end() :]
            else:
                # Buat blok compileOptions di dalam android {
                android_m = re.search(r"android\s*\{", text)
                if android_m:
                    block = (
                        "\n    compileOptions {\n"
                        + desugar_line
                        + "        sourceCompatibility = JavaVersion.VERSION_1_8\n"
                        + "        targetCompatibility = JavaVersion.VERSION_1_8\n"
                        + "    }\n"
                        if is_kts
                        else "\n    compileOptions {\n"
                        + desugar_line
                        + "        sourceCompatibility JavaVersion.VERSION_1_8\n"
                        + "        targetCompatibility JavaVersion.VERSION_1_8\n"
                        + "    }\n"
                    )
                    text = text[: android_m.end()] + block + text[android_m.end() :]

        # 3. Dependency desugar_jdk_libs
        if DESUGAR_DEP not in text:
            dep_line = (
                f'    coreLibraryDesugaring("{DESUGAR_DEP}")\n'
                if is_kts
                else f"    coreLibraryDesugaring '{DESUGAR_DEP}'\n"
            )
            dep_m = re.search(r"dependencies\s*\{", text)
            if dep_m:
                text = text[: dep_m.end()] + "\n" + dep_line + text[dep_m.end() :]
            else:
                text += f"\ndependencies {{\n{dep_line}}}\n"

        # 4. Plugin google-services jika google-services.json tersedia
        if has_google_services and "com.google.gms.google-services" not in text:
            plugin_line = (
                '    id("com.google.gms.google-services")\n'
                if is_kts
                else '    id "com.google.gms.google-services"\n'
            )
            m = re.search(r"plugins\s*\{", text)
            if m:
                idx = text.find("}", m.end())
                if idx != -1:
                    text = text[:idx] + plugin_line + text[idx:]
            else:
                apply_line = (
                    '\nplugins { id("com.google.gms.google-services") }\n'
                    if is_kts
                    else "\napply plugin: 'com.google.gms.google-services'\n"
                )
                text += apply_line

        with open(path, "w", encoding="utf-8") as f:
            f.write(text)
        print(f"OK: Firebase & desugaring dipatch di {path} (google-services.json={has_google_services}).")
        return True

    print("ERROR: android/app/build.gradle(.kts) tidak ditemukan.", file=sys.stderr)
    return False


def main() -> int:
    has_gs = os.path.exists(GOOGLE_SERVICES_JSON)
    print(f"google-services.json detected: {has_gs}")
    patch_manifest()
    patch_settings_gradle(has_gs)
    return 0 if patch_app_gradle(has_gs) else 1


if __name__ == "__main__":
    sys.exit(main())
