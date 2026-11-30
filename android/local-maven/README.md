# local-maven

Gradle looks here FIRST for dependencies, then on Google / Maven Central.
Put only files that Gradle cannot download by itself.

Layout (same as a Maven server):
  com/android/tools/build/transform-api/2.0.0-deprecated-use-gradle-api/
      transform-api-2.0.0-deprecated-use-gradle-api.pom
      transform-api-2.0.0-deprecated-use-gradle-api.jar

Rules:
- Put every file of an artifact (.pom, .module if it exists, .jar or .aar).
  A .pom without its .jar makes Gradle fail instead of using the internet.
- Easiest way: bash android/tools/fetch_maven.sh group:artifact:version
