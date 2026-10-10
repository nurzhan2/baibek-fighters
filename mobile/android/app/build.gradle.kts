import java.util.Properties

plugins {
    id("com.android.application")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// release-подпись берётся из android/key.properties (в git не попадает, см. docs/PUBLISH.md);
// без файла сборка не падает и подписывается debug-ключом — так работают CI и чужие клоны репозитория
val keystoreProps = Properties().apply {
    val f = rootProject.file("key.properties")
    if (f.exists()) f.inputStream().use { load(it) }
}

android {
    namespace = "kz.baibekfighters.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "kz.baibekfighters.app"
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
    }

    // s10: два приложения из одного проекта. client — Baibek Fighters (по умолчанию, см. default-flavor в pubspec),
    // staff — Baibek Staff для администраторов и тренеров (точка входа lib/main_staff.dart).
    buildFeatures {
        resValues = true // название приложения из флейвора (@string/app_name)
    }
    flavorDimensions += "app"
    productFlavors {
        create("client") {
            dimension = "app"
            applicationId = "kz.baibekfighters.app"
            resValue("string", "app_name", "Baibek Fighters")
        }
        create("staff") {
            dimension = "app"
            applicationId = "kz.baibekfighters.staff"
            resValue("string", "app_name", "Baibek Staff")
        }
    }

    signingConfigs {
        create("release") {
            if (keystoreProps.isNotEmpty()) {
                keyAlias = keystoreProps["keyAlias"] as String
                keyPassword = keystoreProps["keyPassword"] as String
                storeFile = rootProject.file(keystoreProps["storeFile"] as String)
                storePassword = keystoreProps["storePassword"] as String
            }
        }
    }

    buildTypes {
        release {
            signingConfig = if (keystoreProps.isNotEmpty()) signingConfigs.getByName("release")
                            else signingConfigs.getByName("debug")
        }
    }
}

// Клиенту сканер не нужен: движок ML Kit (libbarhopper, ~5 МБ на ABI) и модели загружаются только при старте
// камеры-сканера, которого в клиентском приложении нет, — не кладём их в APK/AAB флейвора client.
androidComponents {
    onVariants(selector().withFlavor("app" to "client")) { variant ->
        variant.packaging.jniLibs.excludes.add("**/libbarhopper_v3.so")
        variant.androidResources.ignoreAssetsPatterns.add("mlkit_barcode_models")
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
