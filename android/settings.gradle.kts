pluginManagement {
    val flutterSdkPath =
        run {
            val properties = java.util.Properties()
            file("local.properties").inputStream().use { properties.load(it) }
            val flutterSdkPath = properties.getProperty("flutter.sdk")
            require(flutterSdkPath != null) { "flutter.sdk not set in local.properties" }
            flutterSdkPath
        }

    includeBuild("$flutterSdkPath/packages/flutter_tools/gradle")

    repositories {
        google()
        mavenCentral()
        gradlePluginPortal()
    }
}

plugins {
    id("dev.flutter.flutter-plugin-loader") version "1.0.0"
    id("com.android.application") version "9.1.1" apply false
    id("org.jetbrains.kotlin.android") version "2.4.10" apply false
}

// Building with dart pub get alone can leave Flutter's Android plugin
// metadata absent. Gradle otherwise quietly omits the native plugins and
// creates an installable APK that fails before the first Dart frame.
check(file("../.flutter-plugins-dependencies").isFile) {
    "Missing Flutter Android plugin metadata. Run flutter pub get --enforce-lockfile before building."
}
val requiredNativePlugins = listOf(
    ":jni", ":jni_flutter", ":shared_preferences_android", ":sqflite_android",
    ":flutter_secure_storage", ":google_mlkit_digital_ink_recognition",
    ":google_mlkit_commons", ":file_selector_android", ":webview_flutter_android",
)
val missingNativePlugins = requiredNativePlugins.filter { findProject(it) == null }
check(missingNativePlugins.isEmpty()) {
    "Missing required Android native plugin projects: ${missingNativePlugins.joinToString()}. Run flutter pub get --enforce-lockfile before building."
}

include(":app")
