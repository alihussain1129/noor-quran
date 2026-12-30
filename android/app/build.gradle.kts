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
        applicationId = "com.noor.noor"
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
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
                // Keep the installed launcher name clean; the version suffix still
                // clearly marks a debug-signed personal build as non-distributable.
                versionNameSuffix = "-NOT-FOR-DISTRIBUTION"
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
    implementation("androidx.work:work-runtime-ktx:2.12.0")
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
