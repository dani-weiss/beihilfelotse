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
