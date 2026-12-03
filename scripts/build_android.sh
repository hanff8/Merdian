#!/usr/bin/env bash
set -euo pipefail

# 构建 Merdian Android 包。
#
# 本机没有完整下载 Gradle 发行版时，网络 SSL 会中断导致
# `flutter build apk` 卡在下载 gradle-8.14-all.zip。这里改为复用
# E:\MyDevEnv\.gradle 下已解压的 gradle-8.14.4-bin，配合
# android/gradle/wrapper 里的 distributionUrl 即可离线构建。
#
# 用法：
#   bash scripts/build_android.sh                # debug APK
#   bash scripts/build_android.sh --release      # release APK
#   bash scripts/build_android.sh --aab          # release AAB（上架用）
#
# 环境变量可覆盖：
#   GRADLE_USER_HOME  Android SDK  JAVA_HOME  FLUTTER_BIN

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DEV_ENV="${MERDIAN_DEV_ENV:-/e/MyDevEnv}"

BUILD_MODE="debug"
OUTPUT_AAB=0

for arg in "$@"; do
  case "$arg" in
    --release) BUILD_MODE="release" ;;
    --debug)   BUILD_MODE="debug" ;;
    --aab)     BUILD_MODE="release"; OUTPUT_AAB=1 ;;
    -h|--help)
      sed -n '/^# 构建 Merdian Android 包/,/^#   GRADLE_USER_HOME/p' \
        "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *) echo "未知参数: $arg" >&2; exit 1 ;;
  esac
done

log() { printf '\n==> %s\n' "$*"; }

# Gradle 缓存：复用 MyDevEnv 里已解压的发行版与依赖缓存
export GRADLE_USER_HOME="${GRADLE_USER_HOME:-${DEV_ENV}/.gradle}"

# Android SDK
export ANDROID_HOME="${ANDROID_HOME:-${DEV_ENV}/Android/Sdk}"
export ANDROID_SDK_ROOT="${ANDROID_SDK_ROOT:-${ANDROID_HOME}}"

# Flutter
if ! command -v flutter >/dev/null 2>&1; then
  for candidate in "${FLUTTER_BIN}" "${DEV_ENV}/flutter/bin"; do
    if [[ -n "${candidate}" && -d "${candidate}" ]]; then
      export PATH="${candidate}:${PATH}"
      break
    fi
  done
fi
command -v flutter >/dev/null 2>&1 || {
  echo "找不到 flutter，请设置 FLUTTER_BIN" >&2
  exit 1
}

# JDK：Gradle 需要 JDK，优先用系统 java，否则找 Android Studio 自带 JBR
if [[ -z "${JAVA_HOME:-}" ]]; then
  if command -v java >/dev/null 2>&1; then
    JAVA_BIN="$(readlink -f "$(command -v java)" 2>/dev/null || command -v java)"
    JAVA_HOME="$(cd "$(dirname "${JAVA_BIN}")/.." && pwd -W 2>/dev/null \
      || cd "$(dirname "${JAVA_BIN}")/.." && pwd)"
  elif [[ -d "${DEV_ENV}/../Applications/Scoop/apps/android-studio/current/jbr" ]]; then
    JAVA_HOME="${DEV_ENV}/../Applications/Scoop/apps/android-studio/current/jbr"
  fi
fi
if [[ -n "${JAVA_HOME:-}" ]]; then
  export JAVA_HOME
fi

log "Gradle 用户目录: ${GRADLE_USER_HOME}"
log "Android SDK:     ${ANDROID_HOME}"
log "JAVA_HOME:       ${JAVA_HOME:-(系统默认)}"

# 校验本地 Gradle 发行版是否就绪，避免又卡在联网下载
DIST_VERSION="$(grep -oP 'gradle-\K[0-9.]+(?=-(all|bin)\.zip)' \
  "${ROOT_DIR}/android/gradle/wrapper/gradle-wrapper.properties" || true)"
if [[ -n "${DIST_VERSION}" ]]; then
  if ! find "${GRADLE_USER_HOME}/wrapper/dists" -maxdepth 3 \
      -type d -name "gradle-${DIST_VERSION}" 2>/dev/null | grep -q .; then
    echo "警告: 未在 ${GRADLE_USER_HOME}/wrapper/dists 找到 gradle-${DIST_VERSION}" >&2
    echo "      构建可能尝试联网下载并失败。" >&2
  fi
fi

cd "${ROOT_DIR}"

if [[ "${OUTPUT_AAB}" == "1" ]]; then
  log "构建 release AAB"
  flutter build appbundle --release
  ARTIFACT="${ROOT_DIR}/build/app/outputs/bundle/release/app-release.aab"
else
  log "构建 ${BUILD_MODE} APK"
  flutter build apk --"${BUILD_MODE}"
  ARTIFACT="${ROOT_DIR}/build/app/outputs/flutter-apk/app-${BUILD_MODE}.apk"
fi

if [[ -f "${ARTIFACT}" ]]; then
  log "构建完成"
  # 用 du 而非 ls 计算体积，避免 GB 级别换行
  SIZE="$(du -h "${ARTIFACT}" | cut -f1)"
  printf '  产物: %s\n  体积: %s\n' "${ARTIFACT}" "${SIZE}"
else
  echo "构建结束但未找到产物: ${ARTIFACT}" >&2
  exit 1
fi
