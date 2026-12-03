// 계정 로그인 키 (config/keys.json, git에 올리지 않음). 없으면 빈 값으로 빌드되고 로그인은 "준비 중".
val accountKeys: Map<String, String> = run {
    val f = rootProject.file("../config/keys.json")
    if (!f.exists()) emptyMap()
    else {
        @Suppress("UNCHECKED_CAST")
        val m = groovy.json.JsonSlurper().parse(f) as Map<String, Any?>
        m.mapValues { (_, v) -> v?.toString() ?: "" }
    }
}
fun accountKey(name: String) = accountKeys[name].orEmpty()

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

android {
    namespace = "kr.tg.announcer_app"
    compileSdk = flutter.compileSdkVersion
    // whisper_ggml(whisper.cpp)이 요구하는 NDK
    ndkVersion = "29.0.13113456"

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "kr.tg.announcer_app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        // whisper_ggml 최소 요구(API 24, 안드로이드 7). 13 미만 기기도 모든 기능을 쓴다.
        minSdk = 24
        targetSdk = flutter.targetSdkVersion
        // Uses the version code from pubspec.yaml. When using split APKs, 1000 * ABI_VERSION
        // is added automatically by Flutter. (https://developer.android.com/studio/build/configure-apk-splits#configure-APK-versions)
        // You can force using the value of versionCode by specifying the `-P force-version-code-ignoring-abi=true`
        // flag during build.
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        val kakaoKey = accountKey("kakaoNativeAppKey")
        manifestPlaceholders["kakaoScheme"] = if (kakaoKey.isEmpty()) "kakao-not-configured" else "kakao" + kakaoKey
        manifestPlaceholders["naverClientId"] = accountKey("naverClientId")
        manifestPlaceholders["naverClientSecret"] = accountKey("naverClientSecret")
        manifestPlaceholders["naverClientName"] = accountKey("naverClientName").ifEmpty { "My Diction" }
    }

    buildTypes {
        release {
            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")
            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")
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
