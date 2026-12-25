// 1. Sab se upar ye plugins block add karein
plugins {
    id("com.google.gms.google-services") version "4.4.2" apply false
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// ... baaki aapka purana code niche wese hi rahe ga ...
val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

// Older Flutter plugins (e.g. tflite_flutter) compile Java for 1.8 but leave Kotlin on the
// JDK default (25), which Gradle rejects. Make each plugin's Kotlin target match its Java target.
subprojects {
    tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinJvmCompile>().configureEach {
        val javaTaskName = name.replace("Kotlin", "JavaWithJavac")
        if (project.tasks.names.contains(javaTaskName)) {
            compilerOptions.jvmTarget.set(
                project.provider {
                    val javaTask = project.tasks.getByName(javaTaskName) as JavaCompile
                    org.jetbrains.kotlin.gradle.dsl.JvmTarget.fromTarget(javaTask.targetCompatibility)
                }
            )
        }
    }
}

// Old plugins (e.g. tflite_flutter, compileSdk 31) are too old for the AndroidX libraries they
// now resolve to. Compile every plugin against at least API 36, Flutter's default.
subprojects {
    plugins.withId("com.android.library") {
        extensions.configure<com.android.build.api.variant.LibraryAndroidComponentsExtension> {
            finalizeDsl { android ->
                if ((android.compileSdk ?: 0) < 36) android.compileSdk = 36
            }
        }
    }
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}