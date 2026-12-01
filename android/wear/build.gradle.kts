import org.jetbrains.kotlin.gradle.dsl.JvmTarget

plugins {
    alias(libs.plugins.android.application)
    alias(libs.plugins.kotlin.android)
    alias(libs.plugins.kotlin.compose)
    alias(libs.plugins.kotlin.serialization)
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
        versionCode = providers.environmentVariable("VERSION_CODE").orNull?.toIntOrNull() ?: 1
        versionName = "1.2.0"
    }

    // The same shared debug key as the phone app, so test builds of both install together.
    signingConfigs {
        getByName("debug") {
            storeFile = file("../app/debug.keystore")
            storePassword = "android"
            keyAlias = "androiddebugkey"
            keyPassword = "android"
        }
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    buildFeatures { compose = true }

    testOptions { unitTests.isIncludeAndroidResources = true }
}

kotlin {
    compilerOptions { jvmTarget.set(JvmTarget.JVM_17) }
}

dependencies {
    implementation(libs.kotlinx.serialization.json)
    implementation(libs.androidx.core.ktx)
    implementation(libs.androidx.activity.compose)
    implementation(platform(libs.compose.bom))
    implementation(libs.compose.ui)
    implementation(libs.compose.ui.graphics)
    implementation("androidx.compose.foundation:foundation")
    implementation(libs.play.services.wearable)
    implementation(libs.wear.complications.source)
    implementation(libs.wear.tiles)
    implementation(libs.wear.protolayout)
    implementation(libs.guava)
    testImplementation(libs.junit)
}
