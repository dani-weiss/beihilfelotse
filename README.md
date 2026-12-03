# Beihilfe-Kompass

Flutter-App (Android, iOS), mit der Beamte ihre Arztrechnungen verwalten:
Was ist bei Beihilfe und PKV eingereicht, was wurde erstattet, und wann
lohnt sich das Einreichen mit Blick auf Kostendämpfungspauschale und
Beitragsrückerstattung? Alle Daten bleiben lokal auf dem Gerät.

## Aufbau

- `packages/kompass_core/`: Datenmodell und Rechenlogik, reines Dart mit Tests.
- `docs/fachkonzept.md`: Regeln, Annahmen, offene Fragen.
- `app/`: die Flutter-App (folgt in Schritt 2).

## Plan

1. Fachlogik und Datenmodell ✔
2. App-Grundgerüst: manuelle Erfassung, verschlüsselte lokale DB, Dashboard
3. Fotografieren und On-Device-Texterkennung für Rechnungen und Bescheide
4. Erinnerungen, Test über TestFlight und Play Internal Testing

## Tests

```sh
cd packages/kompass_core
dart pub get
dart test
```
