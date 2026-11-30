import 'package:intl/intl.dart';

/// Legge un numero scritto dall'utente accettando sia "," sia "." come
/// separatore decimale (es. "0,40", "0.40", "1.234,56", "1,234.56").
/// Restituisce null se il testo non è un numero valido.
double? parseNumber(String input) {
  var s = input.trim().replaceAll(RegExp(r'[\s€]'), '');
  if (s.isEmpty) return null;

  final lastComma = s.lastIndexOf(',');
  final lastDot = s.lastIndexOf('.');
  if (lastComma >= 0 && lastDot >= 0) {
    // Entrambi presenti: l'ultimo è il separatore decimale, l'altro è delle migliaia
    if (lastComma > lastDot) {
      s = s.replaceAll('.', '').replaceAll(',', '.');
    } else {
      s = s.replaceAll(',', '');
    }
  } else {
    s = s.replaceAll(',', '.');
  }
  return double.tryParse(s);
}

/// Formatta un numero per la visualizzazione in italiano (es. 1.234,56).
String fmtNum(num value, int decimals) =>
    NumberFormat.decimalPatternDigits(locale: 'it_IT', decimalDigits: decimals).format(value);

/// Formatta un importo in euro (es. "€ 1.234,56").
String fmtEur(num value, [int decimals = 2]) => '€ ${fmtNum(value, decimals)}';

/// Formatta un numero da precompilare in un campo di testo:
/// virgola decimale, niente separatore delle migliaia, niente zeri inutili.
String fmtInput(num value, {int minDecimals = 0, int maxDecimals = 3}) =>
    NumberFormat('0.${'0' * minDecimals}${'#' * (maxDecimals - minDecimals)}', 'it_IT').format(value);
