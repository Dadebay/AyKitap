allprojects {
    repositories {
        google()
        mavenCentral()
    }
    // Flutter's engine repo answers 403 (not 404) for artifacts it does not
    // host. Dynamic version ranges (OneSignal's firebase-messaging
    // [23.0.8, 24.0.99], cardview, browser) make Gradle list versions in every
    // repo, so that 403 fails the build. Only ask it for Flutter's own group.
    repositories.configureEach {
        if (this is MavenArtifactRepository && url.host == "storage.googleapis.com") {
            content { includeGroupByRegex("io\\.flutter.*") }
        }
    }
    // OneSignal 5.11.0 declares these with version ranges ("[1.0.0, 1.0.99]").
    // A range makes Gradle fetch maven-metadata.xml, which fails whenever Google
    // Maven is blocked/unreachable even though the artifacts are already in the
    // Gradle cache. Pin each range to the version OneSignal prefers.
    val oneSignalRangePins = mapOf(
        "com.google.firebase:firebase-messaging" to "24.0.0",
        "androidx.work:work-runtime" to "2.8.1",
        "androidx.cardview:cardview" to "1.0.0",
        "androidx.browser:browser" to "1.3.0",
        "androidx.appcompat:appcompat" to "1.3.1",
    )
    configurations.configureEach {
        resolutionStrategy.eachDependency {
            val pinned = oneSignalRangePins["${requested.group}:${requested.name}"]
            if (pinned != null && requested.version?.startsWith("[") == true) {
                useVersion(pinned)
                because("avoid maven-metadata.xml lookup for OneSignal version ranges")
            }
        }
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()
rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory = newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}
// Some plugins (e.g. file_picker) still compile against android-34 while
// flutter_plugin_android_lifecycle requires 36+. Raise library modules to 36.
subprojects {
    val raiseCompileSdk: Project.() -> Unit = {
        if (plugins.hasPlugin("com.android.library")) {
            val android = extensions.findByName("android")
            if (android != null) {
                val current =
                    (android.javaClass.methods
                        .firstOrNull { it.name == "getCompileSdkVersion" && it.parameterCount == 0 }
                        ?.invoke(android) as? String)
                        ?.removePrefix("android-")
                        ?.toIntOrNull() ?: 0
                if (current < 36) {
                    android.javaClass.methods
                        .first { it.name == "compileSdkVersion" && it.parameterTypes.singleOrNull() == Int::class.javaPrimitiveType }
                        .invoke(android, 36)
                }
            }
        }
    }
    if (state.executed) raiseCompileSdk() else afterEvaluate { raiseCompileSdk() }
}
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
