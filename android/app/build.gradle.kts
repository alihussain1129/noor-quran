import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

val keyProps = Properties().apply {
    val f = rootProject.file("${System.getProperty("user.home")}/Android/NoorSigning/key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

android {
    namespace = "com.noor.noor"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "com.noor.noor"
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
        manifestPlaceholders["appLabel"] = "Noor"
    }

    signingConfigs {
        if (keyProps.getProperty("storeFile") != null) {
            create("release") {
                storeFile = rootProject.file(keyProps.getProperty("storeFile"))
                storePassword = keyProps.getProperty("storePassword")
                keyAlias = keyProps.getProperty("keyAlias")
                keyPassword = keyProps.getProperty("keyPassword")
            }
        }
    }

    buildTypes {
        release {
            // Real key when android/key.properties exists. Otherwise the debug
            // key is only a placeholder, and the task-graph check at the bottom
            // of this file blocks release builds unless ALLOW_DEBUG_SIGNING=1.
            signingConfig =
                signingConfigs.findByName("release") ?: signingConfigs.getByName("debug")
            if (signingConfigs.findByName("release") == null) {
                // Debug-signed release build: label it so it is never shipped by mistake.
                versionNameSuffix = "-NOT-FOR-DISTRIBUTION"
                manifestPlaceholders["appLabel"] = "Noor (NOT FOR DISTRIBUTION)"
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
    // Used by native prayer-alarm workers that recalculate after system time changes.
    implementation("androidx.work:work-runtime-ktx:2.10.5")
}

// Release safeguard: a release build must be signed with the real key.
gradle.taskGraph.whenReady {
    val releaseBuild = allTasks.any {
        it.name.contains("Release", ignoreCase = true) &&
            (it.name.startsWith("assemble") || it.name.startsWith("bundle") ||
                it.name.startsWith("package"))
    }
    val hasRealKey = android.signingConfigs.findByName("release") != null
    val allowed = System.getenv("ALLOW_DEBUG_SIGNING") == "1"
    if (releaseBuild && !hasRealKey && !allowed) {
        throw GradleException(
            "Release build blocked: android/key.properties is missing, so the APK " +
                "would be signed with the debug key. Create it, or set " +
                "ALLOW_DEBUG_SIGNING=1 for a local test build that must not be shipped."
        )
    }
}
