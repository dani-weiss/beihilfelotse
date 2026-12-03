# Beihilfelotse

Flutter-App (Android, iOS), mit der Beamte ihre Arztrechnungen verwalten:
Was ist bei Beihilfe und PKV eingereicht, was wurde erstattet, und wann
lohnt sich das Einreichen mit Blick auf Kostendämpfungspauschale und
Beitragsrückerstattung? Alle Daten bleiben lokal auf dem Gerät.

## Aufbau

- Flutter-App im Wurzelverzeichnis (`lib/`, `test/`, `android/`, `ios/`), App-ID `de.beihilfelotse`.
- `packages/lotse_core/`: Datenmodell und Rechenlogik, reines Dart mit eigenen Tests.
- `docs/fachkonzept.md`: Regeln, Annahmen, offene Fragen.

## Plan

1. Fachlogik und Datenmodell ✔
2. App-Grundgerüst: manuelle Erfassung, verschlüsselte lokale DB, Dashboard ✔
3. Fotografieren und On-Device-Texterkennung für Rechnungen und Bescheide ✔
4. Erinnerungen, Test über TestFlight und Play Internal Testing

## App starten

Flutter-Version ist in `.fvmrc` festgelegt (3.50.1):

```sh
fvm install
fvm flutter pub get
fvm flutter run
```

## Tests

```sh
fvm flutter test

cd packages/lotse_core
fvm dart pub get
fvm dart test
```

## iOS-Builds mit Xcode Cloud (TestFlight)

`ios/ci_scripts/ci_post_clone.sh` installiert Flutter in der Version aus
`.fvmrc`, erzeugt die Xcode-Konfiguration mit der Build-Nummer von Xcode
Cloud (`CI_BUILD_NUMBER`) und führt `pod install` aus. Den Workflow selbst
legt man in Xcode an (Product > Xcode Cloud > Create Workflow):

- Start: Änderungen am Branch `main`, nur bei Dateien unter `lib/`, `ios/`,
  `packages/` und `pubspec.*`
- Aktion: Archive, Plattform iOS, Scheme `Runner`, Vorbereitung „TestFlight
  (Internal Testing Only)“
- Nachher: TestFlight Internal Testing mit der eigenen Testgruppe

