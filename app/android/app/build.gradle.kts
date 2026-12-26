plugins {
    id("com.google.gms.google-services")
    id("com.android.application")
    id("org.jetbrains.kotlin.android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

// One source for the size, hash and address of the Golf pack.
abstract class UncannyManifest : DefaultTask() {
    @get:InputFile
    @get:PathSensitive(PathSensitivity.NONE)
    abstract val source: RegularFileProperty

    @get:OutputDirectory
    abstract val assets: DirectoryProperty

    @TaskAction
    fun copy() {
        val target = assets.file("uncanny/uncanny_pack.json").get().asFile
        target.parentFile.mkdirs()
        source.get().asFile.copyTo(target, overwrite = true)
    }
}
val uncannyManifest = tasks.register<UncannyManifest>("uncannyManifest") {
    source = file("../../tool/uncanny_pack.json")
}
androidComponents.onVariants { variant ->
    variant.sources.assets?.addGeneratedSourceDirectory(uncannyManifest, UncannyManifest::assets)
}

android {
    namespace = "cl.nuestrorincon.nuestro_rincon"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = "28.2.13676358"
    androidResources {
        // The original Golf game weighs 528 MB and is downloaded on demand; a
        // local copy left in the assets must never travel inside the APK.
        ignoreAssetsPatterns += "!*.pck"
    }
    if (providers.gradleProperty("target-platform").orNull == "android-arm64") {
        // Newer Flutter plugins reset defaultConfig ABI filters after the DSL.
        // Apply the same restriction at packaging so transitive AARs cannot
        // reintroduce libraries for architectures without a Flutter engine.
        packaging.jniLibs.excludes += setOf(
            "lib/armeabi-v7a/**", "lib/x86/**", "lib/x86_64/**"
        )
    }

    compileOptions {
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    defaultConfig {
        // TODO: Specify your own unique Application ID (https://developer.android.com/studio/build/application-id.html).
        applicationId = "cl.nuestrorincon.nuestro_rincon"
        // The published APK is ARM64. Also filter transitive Godot JNI libraries;
        // Flutter's --target-platform alone only filters Flutter's libraries.
        if (providers.gradleProperty("target-platform").orNull == "android-arm64") {
            ndk { abiFilters += "arm64-v8a" }
        }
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

    signingConfigs {
        if (System.getenv("ANDROID_KEYSTORE_PATH") != null) {
            create("distribution") {
                storeFile = file(System.getenv("ANDROID_KEYSTORE_PATH"))
                storePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD")
                keyAlias = System.getenv("ANDROID_KEY_ALIAS")
                keyPassword = System.getenv("ANDROID_KEY_PASSWORD")
            }
        }
    }
    buildTypes {
        release {
            // Preserve the current certificate locally and restore it explicitly in CI.
            check(System.getenv("CI") != "true" || System.getenv("ANDROID_KEYSTORE_PATH") != null) {
                "CI release requires the preserved distribution signing key"
            }
            signingConfig = signingConfigs.findByName("distribution") ?: signingConfigs.getByName("debug")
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
    // Same engine version as the supplied original Windows executable.
    implementation("org.godotengine:godot:4.8.0.stable")
    testImplementation("junit:junit:4.13.2")
    // Android only gives an empty org.json to the unit tests.
    testImplementation("org.json:json:20240303")
}
