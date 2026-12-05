/// Rechtstexte der App: Kontakt (Impressum), Datenschutzerklärung und
/// Nutzungsbedingungen.
///
/// Wird ein Text inhaltlich geändert, hier den Stand anpassen. Bei den
/// Nutzungsbedingungen außerdem [termsVersion] erhöhen: Dann fragt die App
/// beim nächsten Start erneut nach der Zustimmung.
library;

/// Version der Nutzungsbedingungen, der zugestimmt werden muss.
const termsVersion = 1;

class LegalSection {
  const LegalSection(this.heading, this.paragraphs);

  /// Überschrift; `null` für einen einleitenden Absatz.
  final String? heading;
  final List<String> paragraphs;
}

class LegalDocument {
  const LegalDocument({
    required this.title,
    required this.stand,
    required this.sections,
  });

  final String title;

  /// z. B. „5. Dezember 2026“.
  final String stand;
  final List<LegalSection> sections;
}

/// Anbieterangaben, an einer Stelle für alle drei Texte.
class Anbieter {
  static const name = 'Daniel Weiss Software';
  static const owner = 'Daniel Weiss';
  static const addressLines = [
    'c/o IP-Management #10265',
    'Ludwig-Erhard-Str. 18',
    '20459 Hamburg',
    'Deutschland',
  ];
  static const phone = '+49 156 78846132';
  static const email = 'support@beihilfelotse.de';
  static const vatId = 'DE306866724';

  static String get postalAddress =>
      [name, 'Inhaber: $owner', ...addressLines].join('\n');
}

const _stand = '5. Dezember 2026';

final imprint = LegalDocument(
  title: 'Kontakt',
  stand: _stand,
  sections: [
    LegalSection('Angaben gemäß § 5 DDG', [Anbieter.postalAddress]),
    const LegalSection('Kontakt', [
      'Telefon: ${Anbieter.phone}\nE-Mail: ${Anbieter.email}',
      'Fragen, Fehler und Wünsche zur App schickst du am besten per E-Mail.',
    ]),
    const LegalSection('Umsatzsteuer-ID', [
      'Umsatzsteuer-Identifikationsnummer gemäß § 27a Umsatzsteuergesetz:\n'
          '${Anbieter.vatId}',
    ]),
    const LegalSection('Verbraucherstreitbeilegung', [
      'Wir sind nicht bereit und nicht verpflichtet, an '
          'Streitbeilegungsverfahren vor einer Verbraucherschlichtungsstelle '
          'teilzunehmen.',
    ]),
  ],
);

final privacyPolicy = LegalDocument(
  title: 'Datenschutzerklärung',
  stand: _stand,
  sections: [
    const LegalSection(null, [
      'Kurz gesagt: Der Beihilfelotse hat kein Konto, keinen Server, keine '
          'Werbung und kein Tracking. Alles, was du in der App erfasst, '
          'bleibt verschlüsselt auf deinem Gerät. Wir als Anbieter sehen '
          'deine Daten nie. Die Einzelheiten stehen unten.',
    ]),
    LegalSection('1. Verantwortlicher', [
      'Verantwortlich im Sinne der Datenschutz-Grundverordnung (DSGVO) ist:\n'
          '${Anbieter.postalAddress}\n'
          'E-Mail: ${Anbieter.email}',
      'Ein Datenschutzbeauftragter ist nicht bestellt, weil die gesetzlichen '
          'Voraussetzungen dafür nicht vorliegen.',
    ]),
    const LegalSection('2. Welche Daten die App verarbeitet', [
      'Du kannst in der App Personen (Name, Dienstherr, Beihilfesatz, '
          'Kostendämpfungspauschale, Beitragsrückerstattung), Arztrechnungen '
          '(z. B. Datum, Praxis, Betrag, Währung, Notizen, Einreichungs- und '
          'Erstattungsstand), Bescheide von Beihilfe und PKV sowie Fotos und '
          'PDF-Dateien dieser Belege erfassen. Das sind zum Teil '
          'Gesundheitsdaten (Art. 9 DSGVO).',
      'Diese Daten werden ausschließlich auf deinem Gerät gespeichert und '
          'verarbeitet. Sie werden nicht an uns oder an Dritte übertragen. '
          'Wir haben keinen Zugriff darauf und können sie weder einsehen noch '
          'wiederherstellen.',
    ]),
    const LegalSection('3. Speicherung und Verschlüsselung', [
      'Die Daten liegen in einer verschlüsselten Datenbank (SQLCipher). Der '
          'Schlüssel wird beim ersten Start zufällig erzeugt und nur im '
          'Schlüsselbund des Geräts abgelegt (iOS-Schlüsselbund bzw. Android '
          'Keystore). Fotos und PDF-Dateien liegen im privaten Speicher der '
          'App, auf den andere Apps keinen Zugriff haben, und sind durch die '
          'Geräteverschlüsselung des Betriebssystems geschützt.',
      'Wenn du die App löschst, werden alle Daten auf dem Gerät gelöscht. '
          'Einzelne Personen, Rechnungen und Belege kannst du jederzeit in '
          'der App löschen.',
    ]),
    const LegalSection('4. Texterkennung', [
      'Die Texterkennung für Rechnungen und Bescheide läuft vollständig auf '
          'deinem Gerät. Fotos, PDF-Dateien und erkannte Texte werden dafür '
          'nicht ins Internet übertragen.',
      'Auf iPhone und iPad nutzt die App dafür das Vision-Framework von '
          'Apple, das Teil des Betriebssystems ist.',
      'Auf Android nutzt die App Google ML Kit (Texterkennung) mit einem '
          'Erkennungsmodell, das in der App enthalten ist. Google gibt an, '
          'dass die ML-Kit-Bibliotheken dabei Diagnose- und Nutzungsdaten an '
          'Google senden: Angaben zum Gerät und zur App (z. B. Modell, '
          'Betriebssystem- und App-Version), Leistungsdaten, Konfiguration '
          'und Fehlercodes der Schnittstelle sowie eine Kennung pro '
          'Installation, die nicht dazu bestimmt ist, dich oder dein Gerät '
          'eindeutig zu identifizieren. Bilder und erkannte Texte gehören '
          'nicht dazu. Google verwendet diese Daten nach eigenen Angaben zur '
          'Fehleranalyse und zur Verbesserung von ML Kit, überträgt sie '
          'verschlüsselt und gibt sie nicht an Dritte weiter.',
      'Rechtsgrundlage ist Art. 6 Abs. 1 lit. f DSGVO. Unser berechtigtes '
          'Interesse liegt darin, eine zuverlässige Texterkennung anzubieten, '
          'ohne deine Belege an einen Server schicken zu müssen. Dabei kann '
          'eine Übermittlung an Google LLC in den USA stattfinden. Google LLC '
          'ist nach dem EU-US Data Privacy Framework zertifiziert (Art. 45 '
          'DSGVO). Weitere Informationen: '
          'https://developers.google.com/ml-kit/android-data-disclosure und '
          'https://policies.google.com/privacy',
      'Wenn du das nicht möchtest, kannst du Rechnungen und Bescheide auch '
          'ohne Foto von Hand eingeben.',
    ]),
    const LegalSection('5. Berechtigungen', [
      'Kamera: um Belege zu fotografieren, nur wenn du das auswählst.\n'
          'Fotos und Dateien: um ein vorhandenes Bild oder PDF zu wählen. Die '
          'App sieht nur die Datei, die du auswählst.\n'
          'Benachrichtigungen: für Erinnerungen an Fristen und an das '
          'Einreichen. Die Erinnerungen werden auf dem Gerät geplant, es gibt '
          'keinen Push-Server.',
      'Du kannst jede Berechtigung in den Einstellungen deines Geräts '
          'jederzeit entziehen.',
    ]),
    const LegalSection('6. Sicherung exportieren', [
      'Wenn du eine Sicherung exportierst, erzeugt die App eine '
          'unverschlüsselte JSON-Datei mit deinen Personen, Rechnungen und '
          'Bescheiden und öffnet das Teilen-Menü deines Geräts. Wohin die '
          'Datei geht (z. B. Dateien-App, Cloud-Speicher, E-Mail), '
          'entscheidest du. Für den gewählten Dienst gelten dessen '
          'Datenschutzbestimmungen.',
    ]),
    const LegalSection('7. Gerätesicherungen des Betriebssystems', [
      'Je nach Einstellung deines Geräts kann das Betriebssystem den '
          'Speicher der App in seine Gerätesicherung aufnehmen (z. B. iCloud-'
          'Backup oder Google-Sicherung). Die Datenbank bleibt dabei '
          'verschlüsselt. Diese Sicherungen verwalten Apple bzw. Google in '
          'eigener Verantwortung, wir haben darauf keinen Zugriff.',
    ]),
    const LegalSection('8. App Store und Google Play', [
      'Wenn du die App über den App Store von Apple oder über Google Play '
          'kaufst und lädst, verarbeiten Apple bzw. Google dabei Daten wie deine '
          'Konto-, Zahlungs- und Gerätedaten in eigener Verantwortung. Wir erhalten von '
          'dort nur zusammengefasste Statistiken (z. B. Anzahl der Downloads) '
          'und, falls du das in den Einstellungen deines Geräts erlaubt hast, '
          'anonyme Absturzberichte. Daraus können wir keine Rückschlüsse auf '
          'dich ziehen.',
    ]),
    const LegalSection('9. Kontakt mit uns', [
      'Wenn du uns per E-Mail oder Telefon kontaktierst, verarbeiten wir '
          'deine Angaben (z. B. E-Mail-Adresse, Name, Inhalt der Nachricht), '
          'um deine Anfrage zu beantworten. Rechtsgrundlage ist Art. 6 '
          'Abs. 1 lit. b DSGVO, soweit es um die Nutzung der App geht, sonst '
          'Art. 6 Abs. 1 lit. f DSGVO. Wir löschen die Daten, wenn die '
          'Anfrage erledigt ist und keine gesetzlichen Aufbewahrungspflichten '
          'bestehen. Bitte schick uns keine Gesundheitsdaten oder Belege, '
          'wenn es nicht nötig ist.',
    ]),
    const LegalSection('10. Keine Analyse, keine Werbung', [
      'Die App enthält keine Werbung, keine Analyse- oder Tracking-Werkzeuge '
          'und keine Werbe-Kennungen. Sie erstellt kein Nutzerprofil.',
    ]),
    const LegalSection('11. Deine Rechte', [
      'Du hast das Recht auf Auskunft (Art. 15 DSGVO), Berichtigung '
          '(Art. 16), Löschung (Art. 17), Einschränkung der Verarbeitung '
          '(Art. 18), Datenübertragbarkeit (Art. 20) und Widerspruch gegen '
          'Verarbeitungen auf Grundlage berechtigter Interessen (Art. 21). '
          'Da deine App-Daten nur auf deinem Gerät liegen, kannst du die '
          'meisten dieser Rechte direkt in der App ausüben, z. B. durch '
          'Bearbeiten, Löschen oder Exportieren.',
      'Außerdem hast du das Recht, dich bei einer '
          'Datenschutz-Aufsichtsbehörde zu beschweren (Art. 77 DSGVO), '
          'insbesondere in dem EU-Mitgliedstaat, in dem du wohnst oder '
          'arbeitest.',
    ]),
    const LegalSection('12. Änderungen', [
      'Wir passen diese Datenschutzerklärung an, wenn sich die App oder die '
          'Rechtslage ändert. Die aktuelle Fassung findest du immer in der '
          'App unter Einstellungen.',
    ]),
  ],
);

final termsOfUse = LegalDocument(
  title: 'Nutzungsbedingungen',
  stand: _stand,
  sections: [
    LegalSection('1. Geltungsbereich', [
      'Diese Bedingungen gelten für die Nutzung der App „Beihilfelotse“ '
          '(im Folgenden „App“). Anbieter ist:\n${Anbieter.postalAddress}\n'
          'E-Mail: ${Anbieter.email}',
      'Mit dem Häkchen beim ersten Start stimmst du diesen Bedingungen zu. '
          'Wie wir mit Daten umgehen, steht in der Datenschutzerklärung.',
    ]),
    const LegalSection('2. Was die App ist', [
      'Die App ist ein Hilfsmittel, mit dem du deine '
          'Arztrechnungen, Einreichungen bei Beihilfe und privater '
          'Krankenversicherung (PKV), Erstattungen und Fristen selbst '
          'verwalten kannst. Sie schätzt anhand deiner Eingaben, was dir '
          'erstattet wird und ob sich das Einreichen bei der PKV im Hinblick '
          'auf eine Beitragsrückerstattung lohnt, und erinnert dich an '
          'Fristen.',
      'Wir stellen Aktualisierungen bereit, soweit das gesetzlich '
          'vorgeschrieben ist, damit die App funktionsfähig und sicher '
          'bleibt. Einen Anspruch auf neue Funktionen gibt es nicht. Die App '
          'läuft auf den Geräten und Betriebssystemversionen, die im App '
          'Store bzw. bei Google Play angegeben sind.',
    ]),
    const LegalSection('3. Kauf', [
      'Die App kaufst du über den App Store von Apple oder über Google '
          'Play. Für Kauf, Bezahlung, Rückerstattung und Widerruf gelten die '
          'Bedingungen des jeweiligen Stores. Deine gesetzlichen Rechte bei '
          'Mängeln der App bleiben unberührt.',
    ]),
    const LegalSection('4. Keine Beratung', [
      'Die App ist keine Rechts-, Steuer- oder Versicherungsberatung und '
          'ersetzt sie nicht. Sie steht in keiner Verbindung zu einer '
          'Beihilfestelle, einem Dienstherrn oder einem '
          'Versicherungsunternehmen.',
      'Voreingestellte Werte wie Beihilfesätze, Kostendämpfungspauschalen '
          'und Antragsfristen sind vereinfacht, können unvollständig oder '
          'veraltet sein und gelten nicht für jeden Einzelfall. Verbindlich '
          'sind allein die für dich geltenden Beihilfevorschriften, dein '
          'Versicherungsvertrag und die Bescheide von Beihilfe und PKV. Prüfe '
          'die Werte in der App und wende dich im Zweifel an deine '
          'Beihilfestelle, deine PKV oder eine fachkundige Beratung.',
    ]),
    const LegalSection('5. Berechnungen, Texterkennung und Erinnerungen', [
      'Berechnungen, Empfehlungen und Hinweise der App sind unverbindliche '
          'Schätzungen. Sie hängen von deinen Eingaben und den voreingestellten Werten ab '
          'und können falsch sein. Die automatische Texterkennung kann '
          'Beträge, Daten oder Namen falsch erkennen. Prüfe erkannte Werte '
          'immer mit dem Beleg.',
      'Erinnerungen und angezeigte Fristen sind ein unverbindlicher Service. '
          'Benachrichtigungen können ausbleiben oder verspätet ankommen, z. B. '
          'wegen Geräte- oder Energiespareinstellungen. Für die Einhaltung '
          'von Antragsfristen und für die Entscheidung, ob und wann du '
          'Rechnungen einreichst, bist du selbst verantwortlich.',
    ]),
    const LegalSection('6. Deine Daten und Sicherungen', [
      'Deine Daten liegen nur auf deinem Gerät. Wir können sie nicht '
          'wiederherstellen. Geht das Gerät verloren, wird die App gelöscht '
          'oder ist die Datenbank beschädigt, können die Daten verloren sein. '
          'Erstelle deshalb regelmäßig eine Sicherung und bewahre deine '
          'Original-Belege so auf, wie es Beihilfe und PKV verlangen.',
    ]),
    const LegalSection('7. Haftung', [
      'Wir haften unbeschränkt für Vorsatz und grobe Fahrlässigkeit, für '
          'Schäden aus der Verletzung des Lebens, des Körpers oder der '
          'Gesundheit, nach dem Produkthaftungsgesetz, bei arglistig '
          'verschwiegenen Mängeln und aus einer ausdrücklich übernommenen '
          'Garantie.',
      'Bei leichter Fahrlässigkeit haften wir nur, wenn wir eine '
          'wesentliche Vertragspflicht verletzen, also eine Pflicht, deren '
          'Erfüllung die ordnungsgemäße Nutzung der App überhaupt erst '
          'ermöglicht und auf deren Einhaltung du regelmäßig vertrauen darfst. '
          'In diesem Fall ist die Haftung auf den bei Vertragsschluss '
          'vorhersehbaren, vertragstypischen Schaden begrenzt. Im Übrigen ist '
          'die Haftung für leichte Fahrlässigkeit ausgeschlossen.',
      'Weil die App ausdrücklich keine Beratung ist und alle Ergebnisse von '
          'deinen Eingaben und deiner eigenen Prüfung abhängen (Abschnitte 4 '
          'und 5), gehört es nicht zu unseren wesentlichen Pflichten, dass '
          'Berechnungen, Empfehlungen, erkannte Werte oder Erinnerungen in '
          'jedem Einzelfall zutreffen. Typische Folgeschäden wie versäumte '
          'Fristen, entgangene Erstattungen oder Beitragsrückerstattungen '
          'sind daher nur in den Fällen des ersten Absatzes erfasst. Für '
          'Datenverlust haften wir nur in dem Umfang, in dem er auch bei '
          'regelmäßiger Sicherung (Abschnitt 6) eingetreten wäre.',
      'Diese Regeln gelten auch für unsere gesetzlichen Vertreter und '
          'Erfüllungsgehilfen.',
    ]),
    const LegalSection('8. Nutzungsrecht', [
      'Du darfst die App für deine eigenen Zwecke und die deiner Angehörigen '
          'nutzen. Es ist nicht erlaubt, die App zu verändern, zu '
          'dekompilieren oder weiterzuverkaufen, soweit das Gesetz dies nicht '
          'ausdrücklich erlaubt. Für den Bezug über den App Store oder Google '
          'Play gelten zusätzlich deren Bedingungen.',
    ]),
    LegalSection('9. Änderungen dieser Bedingungen', [
      'Wir können diese Bedingungen ändern, z. B. wenn neue Funktionen '
          'hinzukommen oder sich die Rechtslage ändert. Bei einer wesentlichen '
          'Änderung fragt die App beim nächsten Start erneut nach deiner '
          'Zustimmung. Ohne Zustimmung kannst du die App nicht weiter nutzen, '
          'deine Daten bleiben aber auf dem Gerät erhalten.',
      'Version der Bedingungen: $termsVersion',
    ]),
    const LegalSection('10. Schlussbestimmungen', [
      'Es gilt das Recht der Bundesrepublik Deutschland. Bist du '
          'Verbraucher, gilt diese Rechtswahl nur, soweit dir dadurch nicht '
          'der Schutz zwingender Vorschriften des Staates entzogen wird, in '
          'dem du deinen gewöhnlichen Aufenthalt hast.',
      'Ist eine Bestimmung unwirksam, bleiben die übrigen wirksam. An die '
          'Stelle der unwirksamen Bestimmung tritt die gesetzliche Regelung.',
    ]),
  ],
);
