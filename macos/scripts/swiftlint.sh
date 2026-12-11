#!/bin/sh
# SwiftLint through the pinned package plugin (Tooling/Package.swift), with the repo's .swiftlint.yml.
# --strict by default (warnings fail); --no-strict is for the Xcode build phase, where warnings stay warnings.
# --fix applies SwiftLint's autocorrections. usage: swiftlint.sh [--no-strict|--fix] [paths...]
set -eu

MACOS="$(CDPATH='' cd -- "$(dirname -- "$0")/.." && pwd)"
REPO="$(dirname -- "$MACOS")"

MODE="--strict"
case "${1:-}" in
  --no-strict) MODE=""; shift ;;
  --fix) MODE="--fix"; shift ;;
esac

if [ "$#" -eq 0 ]; then
  set -- "$MACOS"
fi
# The plugin runs SwiftLint from Tooling/, so relative paths become absolute.
for path do
  shift
  case "$path" in /*) ;; *) path="${PWD}/${path}" ;; esac
  set -- "$@" "$path"
done

if [ "$MODE" = "--fix" ]; then
  CMD="lint --fix"
else
  CMD="lint $MODE"
fi

# A clean environment keeps Xcode's build settings (SDKROOT and friends) from retargeting the plugin build.
# shellcheck disable=SC2086
exec env -i HOME="$HOME" PATH="$PATH" TMPDIR="${TMPDIR:-/tmp}" ${DEVELOPER_DIR:+DEVELOPER_DIR="$DEVELOPER_DIR"} \
  swift package --quiet --package-path "${MACOS}/Tooling" plugin --allow-writing-to-package-directory swiftlint \
  $CMD --quiet --force-exclude --config "${REPO}/.swiftlint.yml" "$@"
