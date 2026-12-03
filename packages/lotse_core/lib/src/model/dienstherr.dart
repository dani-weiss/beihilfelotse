import 'money.dart';
import 'profile.dart';

/// Voreinstellungen je Dienstherr (Bund und 16 Länder, Landesbeamte).
///
/// Die Werte sind Startwerte für das Profil und lassen sich dort ändern.
/// Kommunalbeamte haben oft eine eigene Beihilfestelle (z. B. KVBW),
/// es gelten aber meist dieselben Regeln wie beim Land.
///
/// Stand der Recherche: Dezember 2026. Quellen in docs/fachkonzept.md.
/// [checked] ist `true`, wenn Frist und Pauschale aus einer amtlichen Quelle
/// stammen; sonst sind sie aus Übersichtsseiten und sollten mit dem
/// eigenen Bescheid abgeglichen werden.
enum Dienstherr {
  bund(
    label: 'Bund',
    beihilfestelle: 'Bundesverwaltungsamt (oder Beihilfestelle der Behörde)',
    deadline: ClaimDeadline.months(36),
    deadlineText: '3 Jahre nach dem Rechnungsdatum',
    deductibleText: 'Keine Kostendämpfungspauschale.',
    checked: true,
  ),
  badenWuerttemberg(
    label: 'Baden-Württemberg',
    beihilfestelle: 'Landesamt für Besoldung und Versorgung (LBV)',
    deadline: ClaimDeadline.calendarYears(2),
    deadlineText: 'bis Ende des zweiten Jahres nach dem Rechnungsjahr',
    deductible: Euro.cents(18000),
    deductibleText: 'Pauschale 100 bis 480 € je nach Besoldungsgruppe '
        '(A 13/A 14: 180 €), zählt nach Rechnungsjahr.',
    yearBasis: DeductibleYearBasis.invoiceYear,
    checked: true,
  ),
  bayern(
    label: 'Bayern',
    beihilfestelle: 'Landesamt für Finanzen (LfF)',
    deadline: ClaimDeadline.months(36),
    deadlineText: '3 Jahre',
    deductibleText: 'Keine jährliche Pauschale, aber Eigenbeteiligungen '
        'z. B. für Arzneimittel.',
  ),
  berlin(
    label: 'Berlin',
    beihilfestelle: 'Landesverwaltungsamt Berlin',
    deadline: ClaimDeadline.months(12),
    deadlineText: '1 Jahr nach dem Rechnungsdatum',
    deductibleText: 'Keine Kostendämpfungspauschale.',
  ),
  brandenburg(
    label: 'Brandenburg',
    beihilfestelle: 'Zentrale Bezügestelle des Landes Brandenburg (ZBB)',
    deadline: ClaimDeadline.months(24),
    deadlineText: '2 Jahre nach dem Rechnungsdatum',
    deductibleText: 'Keine Kostendämpfungspauschale.',
  ),
  bremen(
    label: 'Bremen',
    beihilfestelle: 'Performa Nord',
    deadline: ClaimDeadline.months(12),
    deadlineText: '1 Jahr nach dem ersten Rechnungsdatum',
    minimumClaim: Euro.cents(20000),
    deductibleText: 'Keine jährliche Pauschale bekannt. Ein Antrag muss '
        'mehr als 200 € umfassen.',
    checked: true,
  ),
  hamburg(
    label: 'Hamburg',
    beihilfestelle: 'Zentrum für Personaldienste (ZPD)',
    deadline: ClaimDeadline.months(24),
    deadlineText: '2 Jahre nach dem Rechnungsdatum',
    deductibleText: 'Keine jährliche Pauschale, aber Eigenanteile je '
        'Arzneimittel und Fahrt (bis 312 € im Jahr).',
    checked: true,
  ),
  hessen(
    label: 'Hessen',
    beihilfestelle: 'Regierungspräsidium Kassel (Beihilfe)',
    deadline: ClaimDeadline.months(12),
    deadlineText: '1 Jahr nach dem Rechnungsdatum',
    deductibleText: 'Keine Kostendämpfungspauschale.',
  ),
  mecklenburgVorpommern(
    label: 'Mecklenburg-Vorpommern',
    beihilfestelle: 'Landesamt für Finanzen Mecklenburg-Vorpommern',
    deadline: ClaimDeadline.months(12),
    deadlineText: '1 Jahr',
    deductibleText: 'Keine Kostendämpfungspauschale bekannt.',
  ),
  niedersachsen(
    label: 'Niedersachsen',
    beihilfestelle:
        'Niedersächsisches Landesamt für Bezüge und Versorgung (NLBV)',
    deadline: ClaimDeadline.months(12),
    deadlineText: '1 Jahr',
    minimumClaim: Euro.cents(10000),
    deductibleText: 'Keine jährliche Pauschale, aber Eigenbehalte je '
        'Arzneimittel. Ein Antrag muss vermutlich mehr als 100 € umfassen.',
  ),
  nordrheinWestfalen(
    label: 'Nordrhein-Westfalen',
    beihilfestelle: 'Landesamt für Besoldung und Versorgung NRW',
    deadline: ClaimDeadline.months(24),
    deadlineText: '24 Monate nach dem ersten Rechnungsdatum',
    deductibleText: 'Keine Kostendämpfungspauschale mehr (seit 2022).',
    checked: true,
  ),
  rheinlandPfalz(
    label: 'Rheinland-Pfalz',
    beihilfestelle: 'Landesamt für Finanzen (LfF), Koblenz',
    deadline: ClaimDeadline.months(24),
    deadlineText: '2 Jahre nach dem Rechnungsdatum',
    deductible: Euro.cents(30000),
    deductibleText: 'Pauschale 100 bis 750 € je nach Besoldungsgruppe '
        '(A 12 bis A 15: 300 €), 40 € weniger je Kind. Zählt nach '
        'Rechnungsjahr.',
    yearBasis: DeductibleYearBasis.invoiceYear,
  ),
  saarland(
    label: 'Saarland',
    beihilfestelle: 'Zentrale Besoldungsstelle (ZBS)',
    deadline: ClaimDeadline.months(24),
    deadlineText: '2 Jahre',
    deductibleText: 'Pauschale 50 bis 700 € je nach Besoldungsgruppe. '
        'Bitte den Betrag aus dem Bescheid eintragen.',
  ),
  sachsen(
    label: 'Sachsen',
    beihilfestelle: 'Landesamt für Steuern und Finanzen (LSF)',
    deadline: ClaimDeadline.months(24),
    deadlineText: '2 Jahre',
    deductibleText: 'Keine Kostendämpfungspauschale bekannt.',
  ),
  sachsenAnhalt(
    label: 'Sachsen-Anhalt',
    beihilfestelle: 'Bezügestelle Dessau-Roßlau',
    deadline: ClaimDeadline.months(36),
    deadlineText: '3 Jahre (Bundesrecht gilt entsprechend)',
    deductibleText: 'Keine Kostendämpfungspauschale bekannt.',
  ),
  schleswigHolstein(
    label: 'Schleswig-Holstein',
    beihilfestelle: 'Dienstleistungszentrum Personal (DLZP), Kiel',
    deadline: ClaimDeadline.months(24),
    deadlineText: '2 Jahre',
    deductibleText: 'Pauschale je nach Besoldungsgruppe (bis A 9 keine), '
        '25 € weniger je Kind. Bitte den Betrag aus dem Bescheid eintragen.',
  ),
  thueringen(
    label: 'Thüringen',
    beihilfestelle: 'Thüringer Landesamt für Finanzen',
    deadline: ClaimDeadline.months(24),
    deadlineText: '2 Jahre',
    deductibleText: 'Keine Kostendämpfungspauschale bekannt.',
  );

  const Dienstherr({
    required this.label,
    required this.beihilfestelle,
    required this.deadline,
    required this.deadlineText,
    required this.deductibleText,
    this.deductible = Euro.zero,
    this.minimumClaim = Euro.zero,
    this.yearBasis = DeductibleYearBasis.treatmentYear,
    this.checked = false,
  });

  /// Name des Bundeslands bzw. „Bund“.
  final String label;

  /// Stelle, bei der die Beihilfe beantragt wird.
  final String beihilfestelle;

  final ClaimDeadline deadline;

  /// Antragsfrist in Worten, für die Anzeige.
  final String deadlineText;

  /// Vorschlag für die Kostendämpfungspauschale pro Jahr.
  final Euro deductible;

  /// Pauschale bzw. Selbstbehalt in Worten, für die Anzeige.
  final String deductibleText;

  final Euro minimumClaim;

  final DeductibleYearBasis yearBasis;

  /// Werte aus amtlicher Quelle geprüft.
  final bool checked;

  /// Ob der Dienstherr eine jährliche Pauschale hat, die vom Bescheid
  /// abgelesen werden sollte.
  bool get hasAnnualDeductible =>
      this == badenWuerttemberg ||
      this == rheinlandPfalz ||
      this == saarland ||
      this == schleswigHolstein;
}
