#!/bin/sh
# Xcode Cloud: bereitet das Flutter-Projekt vor, bevor Xcode archiviert.
# Läuft automatisch nach dem Klonen (Apple-Konvention: ios/ci_scripts/).

# Bei jedem Fehler abbrechen.
set -e

# Standard-Arbeitsverzeichnis ist ci_scripts, wir brauchen die Repo-Wurzel.
cd "$CI_PRIMARY_REPOSITORY_PATH"

# Dieselbe Flutter-Version wie lokal (.fvmrc) und in GitHub Actions.
FLUTTER_VERSION=$(sed -n 's/.*"flutter": *"\([^"]*\)".*/\1/p' .fvmrc)
echo "Flutter $FLUTTER_VERSION"
git clone https://github.com/flutter/flutter.git --depth 1 -b "$FLUTTER_VERSION" "$HOME/flutter"
export PATH="$PATH:$HOME/flutter/bin"

flutter --version
flutter precache --ios
flutter pub get

# Generated.xcconfig mit der Build-Nummer von Xcode Cloud erzeugen, damit
# jeder Upload zu App Store Connect eine eigene Nummer hat.
flutter build ios --config-only --release --no-codesign \
  --build-number="${CI_BUILD_NUMBER:-1}"

# CocoaPods (sqflite_sqlcipher unterstützt noch kein Swift Package Manager).
HOMEBREW_NO_AUTO_UPDATE=1 brew install cocoapods
cd ios && pod install

exit 0
