#!/usr/bin/env bash
# Downloads Maven artifacts into android/local-maven (same folder layout Gradle
# expects), so Gradle finds them there before trying the internet.
#
# Usage (from the project root, with your working connection/VPN):
#   bash android/tools/fetch_maven.sh com.android.tools.build:transform-api:2.0.0-deprecated-use-gradle-api
# You can pass several group:artifact:version values at once.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)/local-maven"
REPOS=(
  "https://maven.aliyun.com/repository/google"
  "https://maven.aliyun.com/repository/public"
  "https://dl.google.com/dl/android/maven2"
  "https://repo.maven.apache.org/maven2"
  "https://plugins.gradle.org/m2"
)

if [ "$#" -eq 0 ]; then
  echo "Usage: $0 group:artifact:version [...]"
  exit 1
fi

for coord in "$@"; do
  IFS=: read -r group artifact version <<<"$coord"
  path="${group//.//}/$artifact/$version"
  mkdir -p "$ROOT/$path"
  found=0

  for repo in "${REPOS[@]}"; do
    found=0
    for ext in pom module jar aar; do
      file="$ROOT/$path/$artifact-$version.$ext"
      if curl -fsSL --retry 2 -o "$file" "$repo/$path/$artifact-$version.$ext" 2>/dev/null; then
        echo "ok      $artifact-$version.$ext  <- $repo"
        found=1
      else
        rm -f "$file"
      fi
    done
    [ "$found" -eq 1 ] && break
  done

  if [ "$found" -eq 0 ]; then
    rmdir "$ROOT/$path" 2>/dev/null || true
    echo "FAILED  $coord  (download it by hand into local-maven/$path/)"
  fi
done
