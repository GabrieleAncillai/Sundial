import java.io.File
import java.io.FileInputStream
import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android Gradle plugin.
    id("dev.flutter.flutter-gradle-plugin")
}

val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}

// Properties files keep quotes as literal characters. Accept values pasted as
// shell-style strings, and expand a leading ~ in the keystore path.
fun signingValue(key: String): String =
    (keystoreProperties[key] as String).trim().removeSurrounding("\"").removeSurrounding("'")

fun signingFile(value: String): File {
    val path = value.trim().removeSurrounding("\"").removeSurrounding("'")
    val expanded = when {
        path == "~" -> System.getProperty("user.home")
        path.startsWith("~/") -> System.getProperty("user.home") + path.substring(1)
        else -> path
    }
    return file(expanded)
}

android {
    namespace = "app.sundial.Sundial"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // The package id is part of the shipped identity. Do not change it
        // without explicit approval.
        applicationId = "app.sundial.Sundial"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
    }

    packaging {
        jniLibs {
            // The OCR runtimes are large; storing them compressed keeps the
            // download size sane and Android extracts them on install.
            useLegacyPackaging = true
        }
    }

    signingConfigs {
        if (keystorePropertiesFile.exists()) {
            create("release") {
                keyAlias = signingValue("keyAlias")
                keyPassword = signingValue("keyPassword")
                storeFile = signingFile(keystoreProperties["storeFile"] as String)
                storePassword = signingValue("storePassword")
            }
        }
    }

    buildTypes {
        release {
            // Release signing is a user-provided keystore step. The debug key
            // keeps local release builds runnable but is not a production
            // release signature. CI requires the keystore secrets.
            signingConfig = if (keystorePropertiesFile.exists()) {
                signingConfigs.getByName("release")
            } else {
                signingConfigs.getByName("debug")
            }
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

kotlin {
    compilerOptions {
        jvmTarget = org.jetbrains.kotlin.gradle.dsl.JvmTarget.JVM_17
    }
}

dependencies {
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.5")
    // On-device receipt OCR: PP-OCRv6 runs on ONNX Runtime, with OpenCV for
    // detection post-processing and polygonal crops. Both are FLOSS artifacts
    // from Maven Central and ship every ABI the split APKs target.
    implementation("com.microsoft.onnxruntime:onnxruntime-android:1.21.1")
    implementation("org.opencv:opencv:4.13.0")
}

flutter {
    source = "../.."
}
