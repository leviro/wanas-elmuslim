import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// Absent everywhere but on the machine that builds releases; see
// tools/audio/seal.py.
val private = Properties().apply {
    val file = rootProject.file("private.properties")
    if (file.exists()) file.inputStream().use(::load)
}

// The upload key for Google Play, given by the release workflow or whoever
// builds the bundle by hand (docs/releasing.md). Without it a release is signed
// with the debug key, which is enough to try it on a phone.
val uploadKeystore: String? = System.getenv("UPLOAD_KEYSTORE_FILE")

android {
    buildFeatures {
        buildConfig = true
    }

    namespace = "com.wanas.wanasmuslim"
    // flutter_local_notifications 23 needs 37, above Flutter's default.
    compileSdk = maxOf(flutter.compileSdkVersion, 37)
    ndkVersion = flutter.ndkVersion

    compileOptions {
        // Required by flutter_local_notifications for scheduled notifications.
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // Fixed for good once published; iOS uses the same.
        applicationId = "com.wanas.elmuslim"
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
        buildConfigField("String", "AUDIO_KEY", "\"${private.getProperty("audioKey", "")}\"")
        manifestPlaceholders["appName"] = "ونس المسلم"
        // Google Places for the nearby mosques; never committed. Without one
        // the button opens the maps app as before.
        manifestPlaceholders["mapsKey"] =
            private.getProperty("mapsKey") ?: System.getenv("MAPS_API_KEY") ?: ""
    }

    lint {
        // Android lint crashes while analysing in_app_purchase_android's Java
        // (a bug in lint). flutter analyze and the tests still run.
        checkReleaseBuilds = false
    }

    signingConfigs {
        if (uploadKeystore != null) {
            create("upload") {
                storeFile = file(uploadKeystore)
                storePassword = System.getenv("UPLOAD_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("UPLOAD_KEY_ALIAS") ?: "upload"
                keyPassword = System.getenv("UPLOAD_KEYSTORE_PASSWORD")
            }
        }
    }

    buildTypes {
        release {
            signingConfig =
                signingConfigs.getByName(if (uploadKeystore != null) "upload" else "debug")
            // `-Pdev=true` builds a test copy that installs beside the one from
            // Google Play, whose signature a local build cannot match.
            if (project.hasProperty("dev")) {
                applicationIdSuffix = ".dev"
                manifestPlaceholders["appName"] = "ونس (تجربة)"
            }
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
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
}
