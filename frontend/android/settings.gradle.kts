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
    // AGP 8.x, not 9.x. Under AGP 9 the Kotlin Gradle Plugin may no longer be
    // applied by a project, but connectivity_plus 6.x, mobile_scanner 5.x,
    // share_plus 12.x and speech_to_text 7.x all apply it unconditionally,
    // while file_picker 11.x only applies it when AGP < 9. On AGP 9 those two
    // groups need opposite android.builtInKotlin settings, so neither value
    // builds. Every pinned plugin here targets AGP 8, so stay on 8.x until the
    // whole plugin set is bumped to AGP-9-ready majors.
    id("com.android.application") version "8.9.1" apply false
    id("org.jetbrains.kotlin.android") version "2.1.21" apply false
}

include(":app")
