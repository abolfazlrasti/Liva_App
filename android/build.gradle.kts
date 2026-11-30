// Dependency lookup order, for the app and for every plugin:
//   1) "local-maven"   hand-downloaded files
//   2) Aliyun mirrors  instead of Google / Maven Central
//   3) the original servers (last resort)
val localMaven = uri("$rootDir/local-maven")
val aliyunGoogle = uri("https://maven.aliyun.com/repository/google")
val aliyunPublic = uri("https://maven.aliyun.com/repository/public")

allprojects {
    repositories {
        maven { url = localMaven }
        maven { url = aliyunGoogle }
        maven { url = aliyunPublic }
        google()
        mavenCentral()
    }
}

// Plugins such as device_info_plus have their own buildscript block with their
// own repositories. Put the same ones in front of theirs.
subprojects {
    buildscript {
        repositories {
            maven { url = localMaven }
            maven { url = aliyunGoogle }
            maven { url = aliyunPublic }
        }
    }
}

val newBuildDir: Directory =
    rootProject.layout.buildDirectory
        .dir("../../build")
        .get()

rootProject.layout.buildDirectory.value(newBuildDir)

subprojects {
    val newSubprojectBuildDir: Directory =
        newBuildDir.dir(project.name)
    project.layout.buildDirectory.value(newSubprojectBuildDir)
}

subprojects {
    project.evaluationDependsOn(":app")
}

tasks.register<Delete>("clean") {
    delete(rootProject.layout.buildDirectory)
}