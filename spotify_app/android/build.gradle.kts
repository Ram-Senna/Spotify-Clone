import com.android.build.gradle.AppExtension
import com.android.build.gradle.AppPlugin
import com.android.build.gradle.LibraryExtension
import com.android.build.gradle.LibraryPlugin

buildscript {
    val kotlinVersion by extra("2.1.0")

    repositories {
        google()
        mavenCentral()
    }
    dependencies {
        classpath("com.android.tools.build:gradle:8.6.0")
        classpath("org.jetbrains.kotlin:kotlin-gradle-plugin:2.1.0")
    }
}

allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// Custom build directory logic
val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}

// --- FIX FOR PLUGINS & MISSING NAMESPACES ---
subprojects {
    plugins.withType<AppPlugin> {
        extensions.configure<AppExtension> {
            if (namespace == null) {
                namespace = "com.example.${project.name.replace("-", "_")}"
            }
        }
    }
    plugins.withType<LibraryPlugin> {
        extensions.configure<LibraryExtension> {
            if (project.name == "on_audio_query_android") {
                namespace = "com.lucasjosino.on_audio_query"
            } else if (namespace == null) {
                namespace = project.group.toString().ifEmpty {
                    "com.example.${project.name.replace("-", "_")}"
                }
            }
        }
    }
    // Fix Kotlin JVM target to always match Java compile target
    tasks.withType<org.jetbrains.kotlin.gradle.tasks.KotlinCompile>().configureEach {
        kotlinOptions {
            jvmTarget = (tasks.findByName("compileDebugJavaWithJavac") as? org.gradle.api.tasks.compile.JavaCompile)
                ?.targetCompatibility ?: "17"
        }
    }
}