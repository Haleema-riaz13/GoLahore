plugins {
    id("com.android.application")
    id("kotlin-android")
    // Firebase plugin
    id("com.google.gms.google-services")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "com.example.golahore"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_11
        targetCompatibility = JavaVersion.VERSION_11
    }

    defaultConfig {
        // Unique Application ID for GoLahore
        applicationId = "com.example.golahore"

        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion

        // Manual Versioning to fix Downgrade Error
        versionCode = 2002
        versionName = "1.0.1"
    }

    buildTypes {
        release {
            // Signing with the debug keys for now
            signingConfig = signingConfigs.getByName("debug")

            // Keep these OFF for now to avoid R8 missing TensorFlow Lite GPU classes.
            // You can enable them later after final Play Store signing/testing.
            isMinifyEnabled = false
            isShrinkResources = false

            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro"
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_11
    }
}

flutter {
    source = "../.."
}

dependencies {
    // Import the Firebase BoM
    implementation(platform("com.google.firebase:firebase-bom:33.0.0"))

    // Firebase Analytics
    implementation("com.google.firebase:firebase-analytics")

    // TensorFlow Lite for tflite_flutter
    implementation("org.tensorflow:tensorflow-lite:2.14.0")
    implementation("org.tensorflow:tensorflow-lite-gpu:2.14.0")
    implementation("org.tensorflow:tensorflow-lite-gpu-api:2.14.0")
}
