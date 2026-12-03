# Beihilfelotse

Flutter-App (Android, iOS), mit der Beamte ihre Arztrechnungen verwalten:
Was ist bei Beihilfe und PKV eingereicht, was wurde erstattet, und wann
lohnt sich das Einreichen mit Blick auf Kostendämpfungspauschale und
Beitragsrückerstattung? Alle Daten bleiben lokal auf dem Gerät.

## Aufbau

- `packages/lotse_core/`: Datenmodell und Rechenlogik, reines Dart mit Tests.
- `docs/fachkonzept.md`: Regeln, Annahmen, offene Fragen.
- `app/`: die Flutter-App.

## Plan

1. Fachlogik und Datenmodell ✔
2. App-Grundgerüst: manuelle Erfassung, verschlüsselte lokale DB, Dashboard ✔
3. Fotografieren und On-Device-Texterkennung für Rechnungen und Bescheide ✔
4. Erinnerungen, Test über TestFlight und Play Internal Testing

## App einrichten

Die Plattformordner werden einmalig erzeugt (App-ID `de.beihilfelotse`):

```sh
cd app
flutter create --platforms=android,ios --org de --project-name beihilfelotse .
flutter run
```

## Tests

```sh
cd packages/lotse_core
dart pub get
dart test
```
