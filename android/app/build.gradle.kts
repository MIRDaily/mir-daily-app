import java.text.SimpleDateFormat
import java.util.Date

plugins {
    id("com.android.application")
    id("kotlin-android")
    // The Flutter Gradle Plugin must be applied after the Android and Kotlin Gradle plugins.
    id("dev.flutter.flutter-gradle-plugin")
}

/// Hash corto del commit actual, para sellar los builds. Si no hay git (o
/// falla), devuelve "nogit" y el build sigue igual.
fun gitShortSha(): String = try {
    providers.exec {
        commandLine("git", "rev-parse", "--short=8", "HEAD")
        workingDir(rootProject.projectDir.parentFile)
    }.standardOutput.asText.get().trim().ifEmpty { "nogit" }
} catch (e: Exception) {
    "nogit"
}

/// Sufijo del versionName con el hash de git y la fecha, p. ej.
/// "-6e70aa2e-0901.1652". La app lo lee con package_info_plus y lo muestra en
/// una esquina (ver lib/core/build_info.dart). Se aplica a debug Y release
/// porque hoy TODOS los builds son de prueba interna.
/// ANTES DE PUBLICAR EN PLAY: quitarlo del buildType release y pasar
/// `--dart-define=HIDE_BUILD_TAG=true`. (El sufijo `.v5` del applicationId ya
/// se quitó al fijar el id definitivo.)
val buildStampSuffix = "-${gitShortSha()}-${SimpleDateFormat("MMdd.HHmm").format(Date())}"

android {
    namespace = "com.mirdaily.app"
    compileSdk = flutter.compileSdkVersion
    ndkVersion = flutter.ndkVersion

    compileOptions {
        isCoreLibraryDesugaringEnabled = true  // ✅ CORREGIDO: agregado "is" y "="
        sourceCompatibility = JavaVersion.VERSION_17
        targetCompatibility = JavaVersion.VERSION_17
    }

    kotlinOptions {
        jvmTarget = JavaVersion.VERSION_17.toString()
    }

    defaultConfig {
        // ─────────────────────────────────────────────────────────────────
        // La identidad de la app en Google Play. Es DEFINITIVA: una vez
        // publicada, cambiarla no es actualizar la app, es publicar otra
        // distinta —se pierden instalaciones, valoraciones y usuarios—.
        //
        // Coincide a proposito con el esquema de los enlaces profundos
        // (com.mirdaily.app://auth-callback, ver AndroidManifest y
        // AuthService.oauthRedirect), aunque Android no obligue a ello.
        //
        // Antes llevaba el sufijo `.v5` para poder tener v4 y v5 instaladas
        // a la vez y compararlas. Se ha quitado al fijar el id definitivo: si
        // vuelve a hacer falta convivencia, el sitio para eso es un
        // `applicationIdSuffix` en un buildType o flavor, no el id base.
        // ─────────────────────────────────────────────────────────────────
        applicationId = "com.mirdaily.app"
        // You can update the following values to match your application needs.
        // For more information, see: https://flutter.dev/to/review-gradle-config.
        minSdk = flutter.minSdkVersion
        targetSdk = flutter.targetSdkVersion
        versionCode = flutter.versionCode
        versionName = flutter.versionName
        multiDexEnabled = true  // ✅ CORREGIDO: agregado "="
        // Mientras todo sea prueba interna, esta version se instala como OTRA app
        // (com.mirdaily.app.nueva, «MIRDaily nueva»), en debug y en release, para
        // convivir con la instalada. ANTES DE PUBLICAR EN PLAY: quitar el
        // sufijo y volver al nombre definitivo (tanda 17 del plan).
        applicationIdSuffix = ".nueva"
        // Nombre bajo el icono (AndroidManifest: android:label="${appLabel}").
        manifestPlaceholders["appLabel"] = "MIRDaily nueva"
    }

    buildTypes {
        debug {
            versionNameSuffix = buildStampSuffix
        }
        release {
            versionNameSuffix = buildStampSuffix

            // TODO: Add your own signing config for the release build.
            // Signing with the debug keys for now, so `flutter run --release` works.
            signingConfig = signingConfigs.getByName("debug")

            // R8 se ejecuta en release; sin reglas de keep rompe
            // flutter_local_notifications (Gson "Missing type parameter.").
            isMinifyEnabled = true
            isShrinkResources = true
            proguardFiles(
                getDefaultProguardFile("proguard-android-optimize.txt"),
                "proguard-rules.pro",
            )
        }
    }
}

flutter {
    source = "../.."
}

dependencies {
    // ✅ CORREGIDO: paréntesis en lugar de comillas simples
    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")
    implementation("androidx.multidex:multidex:2.0.1")
}
