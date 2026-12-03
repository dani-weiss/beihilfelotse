# Fachkonzept Beihilfelotse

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

## Rechenlogik (Paket `lotse_core`)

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

## Fotografieren und Erkennen

Die Texterkennung läuft vollständig auf dem Gerät: auf Android mit Google
ML Kit, auf iOS mit Apples Vision-Framework (das ML-Kit-Plugin stürzt auf
iOS mit Swift Package Manager ab, weil seine Modelldateien fehlen).
Quellen: Kamera, Fotogalerie oder eine Datei auf dem Handy (Bild oder PDF,
z. B. aus Downloads oder einem Mail-Anhang). Bei PDFs mit Textebene wird der
Text direkt gelesen (pdfrx/PDFium), gescannte PDF-Seiten werden gerendert
und wie Fotos erkannt (höchstens 10 Seiten). Fotos und PDFs liegen im
privaten Dokumentenordner der App (`anhaenge/`).

- **Rechnung** (`parseInvoiceText`): Betrag über Stichwörter wie
  „Rechnungsbetrag“ oder „Gesamtbetrag“, sonst der größte Betrag.
  Rechnungsdatum über „Rechnungsdatum“, sonst das späteste Datum.
  Behandlungsdatum über „Behandlungsdatum“ o. Ä., sonst das früheste Datum
  (Geburts- und Fälligkeitsdaten werden ignoriert). Arzt: erste Zeile mit
  „Dr.“, „Praxis“, „Apotheke“ usw. Fremdwährung über ISO-Code oder „$U“.
- **Bescheid** (`parseDecisionText`): Jede Zeile mit Datum und Betrag ist
  eine Position. Der erste Betrag ist der Rechnungsbetrag, der letzte die
  Erstattung. Tabellenspalten, die ML Kit getrennt liefert, werden über die
  Zeilenhöhe wieder zusammengesetzt (`reconstructRows`).
- **Zuordnung** (`matchDecision`): gleicher Betrag (±1 Cent), dann
  bevorzugt „eingereicht“ und das nächstliegende Datum.

Alle erkannten Werte sind Vorschläge und werden vor dem Speichern angezeigt.

## Erinnerungen (`planReminders`)

Lokale Benachrichtigungen, ohne Server. Die App plant nach jeder Änderung
alle Erinnerungen neu. Die Termine hängen nur von den Daten ab, jeweils um
9 Uhr Ortszeit. Pro Person abschaltbar.

- **Beihilfe-Frist:** 30, 60 oder 90 Tage vor Ablauf (Einstellung) und noch
  einmal 14 Tage vorher. Rechnungen mit derselben Frist werden
  zusammengefasst. Ist die Frist schon sehr nah, kommt die Erinnerung am
  nächsten Morgen.
- **Beihilfe lohnt sich:** sobald der erwartete Betrag über der Pauschale
  liegt. 14 Tage nach der neuesten offenen Rechnung, dann alle 14 Tage.
- **PKV lohnt sich:** sobald der PKV-Anteil eines Jahres die BRE übersteigt
  oder die BRE ohnehin verloren ist, im selben Rhythmus.
- **Jahresende PKV:** am 10. Januar für das Vorjahr, wenn noch Rechnungen
  offen sind und sie unter der BRE liegen. Dann heißt es: zurückhalten
  (Status „zurückgehalten“) oder doch einreichen.

Höchstens 40 Erinnerungen werden gleichzeitig geplant, weil iOS nur 64
vorhält.

## Bewusste Vereinfachungen (bitte prüfen)

1. Die Pauschale wird je nach Einstellung pro **Behandlungsjahr** oder pro
   **Jahr der Rechnungsstellung** gerechnet. Baden-Württemberg nutzt das
   Rechnungsjahr. Der Saldo eines Jahres kann deshalb Rechnungen aus zwei
   Behandlungsjahren mischen, wenn eine Behandlung im Dezember erst im
   Januar abgerechnet wird.
2. Die BRE ist ein Betrag pro Jahr (Standardwert, je Jahr in der Übersicht
   änderbar). Gestaffelte BRE (mehrere leistungsfreie
   Jahre in Folge) und der steuerliche Effekt sind noch nicht modelliert.
3. Ob eine Einreichung nur bei der Beihilfe die BRE gefährdet, hängt vom
   Tarif ab. Die App nimmt an: nein.
4. Für die PKV gibt es noch keine Fristenprüfung.
5. Fremdwährung: Der Euro-Betrag wird mit dem eingegebenen Kurs umgerechnet
   (z. B. Botschaftskurs) und dann fest gespeichert.

## Baden-Württemberg (Daniels Dienstherr, LBV)

Voreinstellung `Dienstherr.badenWuerttemberg`:

- **Kostendämpfungspauschale** je Kalenderjahr, in dem Aufwendungen „in
  Rechnung gestellt sind“, gestaffelt nach Besoldungsgruppe. 180 € gelten
  für aktive Beamte in A 13–A 14, R 1, W 1, H 1–H 2 (Versorgungsempfänger
  140 €). Laut LBV-FAQ zur BVO-Novelle (in Kraft seit 1.1.2026) bleibt die
  Pauschale bestehen. Das BVerwG hatte 2024 die alte Staffelung mangels
  gesetzlicher Grundlage für unwirksam erklärt (5 C 5.22). Ob und wie das
  Land das neu geregelt hat, ist noch nicht bestätigt.
- **Antragsfrist:** Beihilfe nur, wenn sie vor Ablauf der beiden
  Kalenderjahre beantragt wird, die auf das Jahr des Entstehens der
  Aufwendungen oder der ersten Ausstellung der Rechnung folgen.
- **Mindestbetrag:** keiner gefunden.
- **Auslandsrechnungen:** Die neue BVO hat eigene Paragrafen (§§ 57–59),
  die Umrechnungsregel ist noch nicht geprüft.

## Alle Dienstherren (Voreinstellungen)

Die Tabelle steht im Code als `enum Dienstherr`. Die Werte sind Startwerte im
Profil, alles bleibt änderbar. Die App zeigt beim Anlegen die Beihilfestelle,
die Frist und die Pauschale an. Bei „ungeprüft“ zeigt sie außerdem einen
Hinweis, die Werte mit dem Bescheid abzugleichen. Stand: Dezember 2026.

| Dienstherr | Beihilfestelle | Antragsfrist | Pauschale pro Jahr (Vorschlag) | Quelle |
|---|---|---|---|---|
| Bund | Bundesverwaltungsamt | 3 Jahre ab Rechnung | keine | amtlich (§ 54 BBhV) |
| Baden-Württemberg | LBV | Ende 2. Jahr nach Rechnungsjahr | 100–480 € (A 13: 180 €), Rechnungsjahr | amtlich |
| Bayern | Landesamt für Finanzen | 3 Jahre | keine (Eigenbeteiligung je Arzneimittel) | ungeprüft |
| Berlin | Landesverwaltungsamt | 1 Jahr ab Rechnung | keine | ungeprüft |
| Brandenburg | Zentrale Bezügestelle (ZBB) | 2 Jahre ab Rechnung | keine | ungeprüft |
| Bremen | Performa Nord | 1 Jahr ab erster Rechnung | keine; Mindestbetrag über 200 € | amtlich (Performa Nord) |
| Hamburg | Zentrum für Personaldienste | 2 Jahre ab Rechnung | keine (Eigenanteile, Grenze 312 €) | amtlich (FAQ Hamburg) |
| Hessen | RP Kassel | 1 Jahr ab Rechnung | keine | ungeprüft |
| Mecklenburg-Vorpommern | Landesamt für Finanzen | 1 Jahr | keine bekannt | ungeprüft |
| Niedersachsen | NLBV | 1 Jahr | keine (Eigenbehalte); Mindestbetrag 100 € | ungeprüft |
| Nordrhein-Westfalen | LBV NRW | 24 Monate | keine (seit 2022) | amtlich (Merkblatt 01/2026) |
| Rheinland-Pfalz | LfF Koblenz | 2 Jahre ab Rechnung | 100–750 € (A 12–A 15: 300 €, −40 € je Kind), Rechnungsjahr | Pauschale amtlich, Frist ungeprüft |
| Saarland | Zentrale Besoldungsstelle | 2 Jahre | 50–700 € (kein Vorschlag) | ungeprüft |
| Sachsen | LSF | 2 Jahre | keine bekannt | ungeprüft |
| Sachsen-Anhalt | Bezügestelle Dessau-Roßlau | 3 Jahre | keine bekannt | ungeprüft |
| Schleswig-Holstein | DLZP Kiel | 2 Jahre | nach Besoldungsgruppe, bis A 9 keine (kein Vorschlag) | ungeprüft |
| Thüringen | Landesamt für Finanzen | 2 Jahre | keine bekannt | ungeprüft |

Quellen:

- RLP, Merkblatt KDP (03/2024): https://lff.rlp.de (LfF18_BEIH009_M_KDP.pdf)
- Bremen, Antragsverfahren: https://www.performanord.bremen.de
- Hamburg, FAQ Beihilfe: https://www.hamburg.de (faq-beihilfe-data.pdf)
- NRW, Merkblatt Beihilfeanspruch (01/2026): https://www.finanzverwaltung.nrw.de
- Niedersachsen, NLBV Informationsblatt Vordr. 2719
- Übersichten: beamten-starter.de (Lexikon Kostendämpfungspauschale),
  einfachverbeamtet.de (Beihilfe 2026), pkvbuddy.com (Einreichung
  Bundesländer), onecept.de (Pauschale Beihilfe Bundesländer)

## Offene Fragen an Daniel
- Gilt die BRE bei der PKV pro Person oder pro Vertrag?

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

- LBV BW, FAQ zur BVO-Novelle: https://lbv.landbw.de/documents/d/guest/2_faq-bvo-novelle-internet
- Neue BVO BW, GBl. 2025 Nr. 104: https://lbv.landbw.de/documents/d/guest/2_gbl-_2025_nr-_104_vom_31-10-2025-signed
- BVerwG, PM 11/2024 zur Kostendämpfungspauschale BW: https://www.bverwg.de/de/pm/2024/11
- Haufe, Tabelle der Pauschalen BW: https://www.haufe.de/oeffentlicher-dienst/personal-tarifrecht/unwirksamkeit-beihilferechtliche-kostendaempfungspauschale_144_619442.html

- § 54 BBhV (Antragsfrist Bund): https://www.gesetze-im-internet.de/bbhv/__54.html
- Übersicht Beihilfe nach Ländern (Maklerseite, Stand Juni 2026, Werte vor
  Nutzung gegen die Landesverordnung prüfen): https://covago.de/?p=13293
- Hallesche, Beratungsblatt Beitragsrückerstattung für Beihilfetarife (PM 115,
  05/2026): https://www.hallesche.de/-/media/druckstuecke/beratungsblatt/pm/115/beratungsblattbeitragsrueckerstattungfuerbeihilfetarifepm115bpdf/beratungsblatt-beitragsrueckerstattung-fuer-beihilfetarife-pm115b.pdf
