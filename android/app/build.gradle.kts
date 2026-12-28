plugins {
    id("com.android.application")
    id("dev.flutter.flutter-gradle-plugin")
}

// A separate debug identity lets the owner test without uninstalling an
// earlier debug-signed APK or losing its local notebook database.
val swordnoteStartupDiagnostic = providers.gradleProperty("swordnoteStartupDiagnostic")
    .map { it == "true" }.orElse(false)

android {
    namespace = "com.swordnote.swordnote"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures {
        resValues = true
    }

    defaultConfig {
        applicationId = "com.swordnote.swordnote"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        resValue("string", "app_name", "SwordNote")

        // Native build config — mirrors CupCake's pattern
        externalNativeBuild {
            cmake {
                arguments.addAll(
                    listOf(
                        "-DCMAKE_BUILD_TYPE=Release",
                        "-DANDROID_ARM_NEON=TRUE",
                        "-DGGML_OPENMP=OFF",
                        "-DGGML_LLAMAFILE=OFF",
                    )
                )
                cppFlags.addAll(listOf("-O3", "-DNDEBUG"))
                cFlags.addAll(listOf("-O3", "-DNDEBUG"))
            }
        }

        ndk {
            abiFilters.addAll(listOf("arm64-v8a"))
        }
    }

    buildTypes {
        release {
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
            // Do not sign a production-identity APK with a disposable debug key.
            // A stable release signing setup is a separate, owner-approved gate.
            signingConfig = null
        }
        debug {
            isMinifyEnabled = false
            isDebuggable = true
            applicationIdSuffix = if (swordnoteStartupDiagnostic.get()) ".startupcheck" else ".debug"
            resValue("string", "app_name", if (swordnoteStartupDiagnostic.get()) "SwordNote Startup Test" else "SwordNote Dev")
            versionNameSuffix = "-debug"
            ndk {
                abiFilters.add("arm64-v8a")
            }
        }
    }

    externalNativeBuild {
        cmake {
            path = file("src/main/cpp/swordnote/CMakeLists.txt")
            version = "3.22.1"
        }
    }

    // Don't compress GGUF models — they're large binary files
    androidResources {
        noCompress += "gguf"
    }

    packagingOptions {
        jniLibs {
            // Transitive AARs can contain libraries for other ABIs. Keep the
            // ARM64-only Flutter engine and packaged native plugins consistent.
            excludes.addAll(listOf("lib/armeabi-v7a/**", "lib/x86/**", "lib/x86_64/**"))
            pickFirsts.add("lib/swordnote_jni.so")
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Future: Add TensorFlow Lite for on-device vision models
    // implementation("org.tensorflow:tensorflow-lite:2.14.0")
}
