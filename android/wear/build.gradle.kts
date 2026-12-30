import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.kotlin.serialization)
    alias(libs.plugins.roborazzi)
}

android {
    namespace = "com.prayertimesasia.wear"
    compileSdk = 36

    defaultConfig {
        // Same id as the phone app: the watch and phone then find each other (Data Layer)
        // and Google Play shows the watch app under the same listing.
        applicationId = "com.prayertimesasia.app"
        minSdk = 30
        targetSdk = 36
        // Phone and watch bundles share one Play listing, so their version numbers must differ.
        // The Play release workflow passes a separate, much higher number for the watch.
        versionCode = providers.environmentVariable("WEAR_VERSION_CODE").orNull?.toIntOrNull() ?: 1
        versionName = "1.2.2"
    }

    // The same shared debug key as the phone app, so test builds of both install together.
    signingConfigs {
        getByName("debug") {
            storeFile = file("../app/debug.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
        // The Play upload key, only present in the "Release to Google Play" workflow.
        val uploadKeystore = providers.environmentVariable("UPLOAD_KEYSTORE_PATH").orNull
        if (uploadKeystore != null) {
            create("upload") {
                storeFile = file(uploadKeystore)
                storePassword = providers.environmentVariable("UPLOAD_KEYSTORE_PASSWORD").get()
                keyAlias = providers.environmentVariable("UPLOAD_KEY_ALIAS").get()
                keyPassword = providers.environmentVariable("UPLOAD_KEY_PASSWORD").get()
            }
        }
    }

    buildTypes {
        release {
            signingConfigs.findByName("upload")?.let { signingConfig = it }
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures { compose = true }

    testOptions {
        unitTests {
            isIncludeAndroidResources = true
            all { it.systemProperty("robolectric.pixelCopyRenderMode", "hardware") }
        }
    }
}

kotlin {
    compilerOptions { jvmTarget.set(JvmTarget.JVM_17) }
}

dependencies {
    implementation(project(":core"))
    implementation(libs.kotlinx.serialization.json)
    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.activity.compose)
    implementation(platform(libs.compose.bom))
    implementation(libs.compose.ui)
    implementation(libs.compose.ui.graphics)
    implementation("androidx.compose.foundation:foundation")
    implementation(libs.androidx.lifecycle.runtime.compose) // the minute count starts again when the screen comes back
    implementation(libs.wear.compose.material) // the Wear OS scroll bar (Google Play Wear quality rule)
    implementation(libs.play.services.wearable)
    implementation(libs.wear.complications.source)
    implementation(libs.wear.tiles)
    implementation(libs.wear.phone.interactions) // turns off the phone's alerts on this watch when it alerts by itself
    implementation(libs.wear.protolayout)
    implementation(libs.guava)
    implementation(libs.androidx.fragment.ktx) // newer fragment than the old one other libraries pull in (Play SDK notice)
    testImplementation(libs.junit)
    // Pictures of the watch pages and the Tile, no emulator (FaceShotsTest).
    testImplementation(libs.robolectric)
    testImplementation(libs.roborazzi)
    testImplementation(libs.roborazzi.compose)
    testImplementation(libs.roborazzi.junit.rule)
    testImplementation(platform(libs.compose.bom))
    testImplementation(libs.compose.ui.test.junit4)
    testImplementation(libs.androidx.test.core)
    testImplementation(libs.androidx.test.ext.junit)
    debugImplementation(libs.wear.tiles.renderer) // draws the Tile in FaceShotsTest; its resources must be in the debug app
    debugImplementation(libs.compose.ui.test.manifest)
}
