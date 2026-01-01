// Test builds are signed with one stable key so each new APK installs as an
// update over the last one and keeps its data. CI supplies the key from the
// REMINDAM_TEST_KEYSTORE_B64 secret (see docs/android-signing.md). Without it,
// Gradle falls back to a throwaway debug key and the APK cannot update an
// install signed with the stable key.
val stableTestKeystore: String? = System.getenv("REMINDAM_TEST_KEYSTORE")

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "io.github.realavdulmouhd.remindam"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    signingConfigs {
        if (stableTestKeystore != null) {
            create("stableTest") {
                storeFile = file(stableTestKeystore!!)
                storeType = "pkcs12"
                storePassword = System.getenv("REMINDAM_TEST_KEYSTORE_PASSWORD")
                keyAlias = "remindam-test"
                keyPassword = System.getenv("REMINDAM_TEST_KEYSTORE_PASSWORD")
            }
        }
    }

    defaultConfig {
        // Provisional until the first signed pilot build. Changing it later
        // makes Android treat the app as a different app.
        applicationId = "io.github.realavdulmouhd.remindam"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        manifestPlaceholders["appLabel"] = "RemindAm"
    }

    buildTypes {
        debug {
            // Test builds install next to pilot and release builds instead
            // of replacing them, and show a different name on the phone.
            applicationIdSuffix = ".test"
            manifestPlaceholders["appLabel"] = "RemindAm Test"
            if (stableTestKeystore != null) {
                signingConfig = signingConfigs.getByName("stableTest")
            }
        }
        release {
            // Release signing is set up before the first pilot build. Until
            // then a release build uses the debug key and must not be shared.
            signingConfig = signingConfigs.getByName("debug")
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
