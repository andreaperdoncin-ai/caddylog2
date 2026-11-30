/// Principio di competenza: una spesa con periodo di validità
/// (startDate/endDate, es. assicurazione, bollo, tagliando a intervallo)
/// viene ripartita sugli anni in proporzione ai giorni coperti.

DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);

DateTime? _parse(dynamic v) {
  if (v is DateTime) return v;
  if (v is String) return DateTime.tryParse(v);
  return null;
}

/// Restituisce la parte di [record]['totalCost'] di competenza dell'anno [year].
/// Se il record non ha un periodo valido, la spesa è tutta nell'anno di 'date'.
double quotaCompetenzaAnno(Map<String, dynamic> record, int year) {
  final cost = (record['totalCost'] as num?)?.toDouble() ?? 0.0;
  final start = _parse(record['startDate']);
  final end = _parse(record['endDate']);

  if (start == null || end == null || end.isBefore(start)) {
    final date = _parse(record['date']);
    return date != null && date.year == year ? cost : 0.0;
  }

  final s = _day(start);
  final e = _day(end);
  final totalDays = e.difference(s).inDays + 1; // estremi inclusi

  final yearStart = DateTime.utc(year, 1, 1);
  final yearEnd = DateTime.utc(year, 12, 31);
  final from = s.isAfter(yearStart) ? s : yearStart;
  final to = e.isBefore(yearEnd) ? e : yearEnd;
  if (to.isBefore(from)) return 0.0;

  final days = to.difference(from).inDays + 1;
  return cost * days / totalDays;
}
