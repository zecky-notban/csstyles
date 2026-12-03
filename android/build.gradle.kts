allprojects {
    repositories {
        google()
        mavenCentral()
    }
}

// ---------------------------------------------------------------------------
// compileSdk enforcement
// ---------------------------------------------------------------------------
// The transitive plugin `super_keyboard` 0.4.2 hardcodes `compileSdk = 34` in
// its own android/build.gradle, while `flutter_plugin_android_lifecycle`
// requires every dependent module to compile against API 36 or newer. That
// combination fails `:super_keyboard:checkDebugAarMetadata` no matter what the
// app module declares, so override the SDK for every Android module after its
// build script has been evaluated (the plugin assigns its value during
// evaluation, which is why a plain `subprojects {}` assignment is overwritten).
fun forceCompileSdk(target: Project) {
    val androidExtension = target.extensions.findByName("android") ?: return
    val forcedCompileSdk = 36
    val applied = androidExtension.javaClass.methods
        .filter { method ->
            method.parameterTypes.size == 1 &&
                method.parameterTypes[0].name in setOf("int", "java.lang.Integer")
        }
        .firstOrNull { method ->
            method.name == "compileSdkVersion" ||
                method.name == "setCompileSdkVersion"
        }
        ?.let { method ->
            method.invoke(androidExtension, forcedCompileSdk)
            true
        } ?: false

    if (applied) {
        target.logger.lifecycle("Forced compileSdk $forcedCompileSdk for ${target.path}")
    }
}

subprojects {
    if (state.executed) {
        // Already configured (e.g. :app, pulled in by evaluationDependsOn below).
        forceCompileSdk(this)
    } else {
        afterEvaluate { forceCompileSdk(this) }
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
subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}
