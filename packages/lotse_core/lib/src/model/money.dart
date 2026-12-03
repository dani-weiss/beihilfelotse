/// Ein Euro-Betrag in Cent. Ganzzahlig, damit keine Rundungsfehler entstehen.
class Euro implements Comparable<Euro> {
  const Euro.cents(this.cents);

  /// Rundet auf ganze Cent (kaufmännisch).
  factory Euro.fromDouble(double euros) => Euro.cents((euros * 100).round());

  static const zero = Euro.cents(0);

  final int cents;

  double get asDouble => cents / 100;

  Euro operator +(Euro other) => Euro.cents(cents + other.cents);
  Euro operator -(Euro other) => Euro.cents(cents - other.cents);
  Euro operator -() => Euro.cents(-cents);

  /// Anteil in Prozent, kaufmännisch auf Cent gerundet.
  Euro percent(num pct) => Euro.cents((cents * pct / 100).round());

  bool get isPositive => cents > 0;
  bool get isNegative => cents < 0;

  Euro clampMin(Euro min) => cents < min.cents ? min : this;
  static Euro max(Euro a, Euro b) => a.cents >= b.cents ? a : b;
  static Euro min(Euro a, Euro b) => a.cents <= b.cents ? a : b;
  static Euro sum(Iterable<Euro> values) =>
      values.fold(Euro.zero, (acc, v) => acc + v);

  bool operator >(Euro other) => cents > other.cents;
  bool operator >=(Euro other) => cents >= other.cents;
  bool operator <(Euro other) => cents < other.cents;
  bool operator <=(Euro other) => cents <= other.cents;

  @override
  int compareTo(Euro other) => cents.compareTo(other.cents);

  @override
  bool operator ==(Object other) => other is Euro && other.cents == cents;

  @override
  int get hashCode => cents.hashCode;

  @override
  String toString() {
    final sign = cents < 0 ? '-' : '';
    final abs = cents.abs();
    final euros = abs ~/ 100;
    final rest = (abs % 100).toString().padLeft(2, '0');
    return '$sign$euros,$rest €';
  }
}

/// Betrag in Originalwährung, z. B. für Rechnungen aus dem Ausland.
class ForeignAmount {
  const ForeignAmount({
    required this.currency,
    required this.amount,
    required this.unitsPerEuro,
  });

  /// ISO-4217-Code, z. B. "UYU".
  final String currency;

  /// Betrag in der Fremdwährung.
  final double amount;

  /// Kurs als "Einheiten Fremdwährung pro Euro" (so wie in der Excel-Liste:
  /// "Pesos pro Euro"). Für Beihilfe im Ausland zählt meist der Kurs, den
  /// Botschaft oder Beihilfestelle vorgeben.
  final double unitsPerEuro;

  Euro toEuro() => Euro.fromDouble(amount / unitsPerEuro);
}
