# Fachkonzept Beihilfe-Kompass

Stand: 3. Dezember 2026. Grundlage sind Daniels bisherige Excel-Liste und
öffentliche Quellen (unten). Alle Regeln sind in der App pro Person
einstellbar, weil sie je Dienstherr und PKV-Tarif verschieden sind.

## Ziel

Beamte (zunächst Daniel und seine Schwester) behalten den Überblick über
Arztrechnungen: was bei Beihilfe und PKV eingereicht ist, was erstattet
wurde, und wann sich das Einreichen lohnt. Alle Daten bleiben verschlüsselt
auf dem Gerät, ohne Cloud-Synchronisierung. Zielplattformen: Android und iOS.

## Begriffe und Regeln

| Begriff | Bedeutung in der App | Einstellung |
|---|---|---|
| Bemessungssatz | Anteil der Beihilfe (z. B. 50 %, 70 %). Der Rest geht an die PKV. | `beihilfeRatePercent`, `pkvRatePercent` |
| Kostendämpfungspauschale | Jährlicher Abzug vom Beihilfeanspruch (in Daniels Excel 180 €). Gibt es nur bei manchen Dienstherren, z. B. BW (100–480 €) oder RLP (150–750 €), je nach Besoldungsgruppe. Für den Bund ist keine bekannt. | `beihilfeAnnualDeductible` |
| Mindestbetrag | Manche Beihilfestellen nehmen Anträge erst ab einer Summe an. | `beihilfeMinimumClaim` |
| Antragsfrist | Bund: 3 Jahre nach Rechnungsdatum (§ 54 BBhV). Länder meist 1–2 Jahre. Nach Ablauf verfällt der Anspruch. | `beihilfeDeadline` |
| Beitragsrückerstattung (BRE) | Die PKV zahlt Beiträge zurück, wenn im Kalenderjahr keine Leistungen aus dem Tarif bezogen wurden. Maßgeblich ist das **Behandlungsdatum**, nicht das Rechnungsdatum. | `expectedPremiumRefund` |

## Rechenlogik (Paket `kompass_core`)

Pro Person und Behandlungsjahr (`YearSummary`):

- **Beihilfe:** Anteil aller Rechnungen nach Bemessungssatz, abzüglich der
  Kostendämpfungspauschale. Die Pauschale wird zuerst von bereits
  eingereichten Rechnungen abgezogen.
- **PKV:** Einreichen lohnt sich, wenn der PKV-Anteil der noch nicht
  eingereichten Rechnungen größer ist als die erwartete BRE. Wurde im Jahr
  schon etwas eingereicht, ist die BRE weg, und der Rest sollte auch
  eingereicht werden.
- **Saldo:** erwartete Beihilfe + (PKV-Erstattung oder BRE) − Rechnungssumme,
  ohne Versicherungsbeiträge. Positiv heißt, man bekommt Geld heraus.

Empfehlungen (`recommendBeihilfe`, `recommendPkv`):

- Beihilfe: einreichen, sobald die Frist näher als `reminderLeadDays` ist.
  Sonst sammeln, solange man unter dem Mindestbetrag oder der Pauschale
  liegt, danach einreichen.
- PKV: während des Jahres sammeln, solange es unter der BRE liegt. Nach
  Jahresende entweder einreichen oder bewusst zurückhalten.

Bescheide (`applyDecision`): Jede Zeile wird einer Rechnung zugeordnet und
mit dem erwarteten Anteil verglichen. Daraus folgt der Status voll erstattet,
teilweise erstattet oder abgelehnt, plus der gekürzte Betrag.

## Bewusste Vereinfachungen (bitte prüfen)

1. Die Pauschale wird pro **Behandlungsjahr** gerechnet. Manche Länder
   rechnen sie pro Jahr der Antragstellung.
2. Die BRE ist ein fester Betrag. Gestaffelte BRE (mehrere leistungsfreie
   Jahre in Folge) und der steuerliche Effekt sind noch nicht modelliert.
3. Ob eine Einreichung nur bei der Beihilfe die BRE gefährdet, hängt vom
   Tarif ab. Die App nimmt an: nein.
4. Für die PKV gibt es noch keine Fristenprüfung.
5. Fremdwährung: Der Euro-Betrag wird mit dem eingegebenen Kurs umgerechnet
   (z. B. Botschaftskurs) und dann fest gespeichert.

## Offene Fragen an Daniel

- Welcher Dienstherr (Bund oder welches Land)? Davon hängen Frist,
  Pauschale und Mindestbetrag ab. Die 180 € passen zu keiner der
  recherchierten Landesregeln exakt.
- Gilt die BRE bei der Debeka pro Person oder pro Vertrag?

## Datenmodell

- `InsuranceProfile`: Person mit allen Einstellungen oben.
- `Invoice`: Behandlungs- und Rechnungsdatum, Leistungserbringer, Betrag
  (optional Fremdwährung mit Kurs), bezahlt am, Notiz, je ein `Claim` für
  Beihilfe und PKV.
- `Claim`: Status (offen, zurückgehalten, eingereicht, erstattet, teilweise,
  abgelehnt), Einreichungsdatum, erstatteter Betrag, Bescheid-Verweis.
- `ReimbursementDecision` mit `DecisionLine`s: ein Bescheid, Zeile pro
  Rechnung.
- `Euro`: Beträge in ganzen Cent.

## Quellen

- § 54 BBhV (Antragsfrist Bund): https://www.gesetze-im-internet.de/bbhv/__54.html
- Übersicht Beihilfe nach Ländern (Maklerseite, Stand Juni 2026, Werte vor
  Nutzung gegen die Landesverordnung prüfen): https://covago.de/?p=13293
- Hallesche, Beratungsblatt Beitragsrückerstattung für Beihilfetarife (PM 115,
  05/2026): https://www.hallesche.de/-/media/druckstuecke/beratungsblatt/pm/115/beratungsblattbeitragsrueckerstattungfuerbeihilfetarifepm115bpdf/beratungsblatt-beitragsrueckerstattung-fuer-beihilfetarife-pm115b.pdf
