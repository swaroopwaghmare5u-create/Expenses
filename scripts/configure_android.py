"""Configures generated Android files with Paisa Lite's native bridge,
permissions, and desugaring support after `flutter create --platforms=android`.
"""
from pathlib import Path
import shutil

ROOT = Path(__file__).resolve().parent.parent
ANDROID_APP = ROOT / "android" / "app"
KOTLIN_DIR = ANDROID_APP / "src" / "main" / "kotlin" / "com" / "paisa" / "lite"
MANIFEST_PATH = ANDROID_APP / "src" / "main" / "AndroidManifest.xml"


def copy_native_bridge() -> None:
    KOTLIN_DIR.mkdir(parents=True, exist_ok=True)
    for name in ("BankNotificationListener.kt", "MainActivity.kt"):
        src = ROOT / "android_bridge" / name
        shutil.copy2(src, KOTLIN_DIR / name)


def patch_manifest() -> None:
    text = MANIFEST_PATH.read_text(encoding="utf-8")
    perms = [
        '<uses-permission android:name="android.permission.USE_BIOMETRIC"/>',
        '<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>',
        '<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>',
    ]
    insert_perms = "\n    ".join(p for p in perms if p not in text)
    if insert_perms:
        text = text.replace(
            "<application",
            f"{insert_perms}\n    <application",
            1,
        )

    service_xml = """
        <service
            android:name=".BankNotificationListener"
            android:label="Paisa Lite Alert Capture"
            android:permission="android.permission.BIND_NOTIFICATION_LISTENER_SERVICE"
            android:exported="true">
            <intent-filter>
                <action android:name="android.service.notification.NotificationListenerService" />
            </intent-filter>
        </service>"""
    if "BankNotificationListener" not in text:
        text = text.replace("</application>", f"{service_xml}\n    </application>", 1)

    MANIFEST_PATH.write_text(text, encoding="utf-8")


def patch_gradle() -> None:
    kts = ANDROID_APP / "build.gradle.kts"
    groovy = ANDROID_APP / "build.gradle"
    if kts.exists():
        t = kts.read_text(encoding="utf-8")
        if "isCoreLibraryDesugaringEnabled" not in t:
            t = t.replace(
                "compileOptions {",
                "compileOptions {\n        isCoreLibraryDesugaringEnabled = true",
                1,
            )
            t += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
        t = t.replace("minSdk = flutter.minSdkVersion", "minSdk = 23")
        kts.write_text(t, encoding="utf-8")
    elif groovy.exists():
        t = groovy.read_text(encoding="utf-8")
        if "coreLibraryDesugaringEnabled" not in t:
            t = t.replace(
                "compileOptions {",
                "compileOptions {\n        coreLibraryDesugaringEnabled true",
                1,
            )
            t += '\ndependencies {\n    coreLibraryDesugaring "com.android.tools:desugar_jdk_libs:2.1.4"\n}\n'
        t = t.replace("minSdk = flutter.minSdkVersion", "minSdk = 23")
        t = t.replace("minSdkVersion flutter.minSdkVersion", "minSdkVersion 23")
        groovy.write_text(t, encoding="utf-8")


if __name__ == "__main__":
    copy_native_bridge()
    patch_manifest()
    patch_gradle()
    print("Android bridge and manifest configured.")
