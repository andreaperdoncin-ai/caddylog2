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
double quotaCompetenzaAnno(Map<String, dynamic> record, int year) =>
    quotaCompetenza(record, DateTime.utc(year, 1, 1), DateTime.utc(year, 12, 31));

/// Restituisce la parte di [record]['totalCost'] di competenza del mese [month] dell'anno [year].
/// Se il record non ha un periodo valido, la spesa è tutta nel mese di 'date'.
double quotaCompetenzaMese(Map<String, dynamic> record, int year, int month) =>
    quotaCompetenza(record, DateTime.utc(year, month, 1), DateTime.utc(year, month + 1, 0));

/// Parte di [record]['totalCost'] di competenza del periodo [from]..[to] (estremi inclusi).
/// Se il record non ha un periodo valido, la spesa è tutta nel giorno di 'date'.
double quotaCompetenza(Map<String, dynamic> record, DateTime from, DateTime to) {
  final cost = (record['totalCost'] as num?)?.toDouble() ?? 0.0;
  final start = _parse(record['startDate']);
  final end = _parse(record['endDate']);
  final periodFrom = _day(from);
  final periodTo = _day(to);

  if (start == null || end == null || end.isBefore(start)) {
    final date = _parse(record['date']);
    if (date == null) return 0.0;
    final d = _day(date);
    return d.isBefore(periodFrom) || d.isAfter(periodTo) ? 0.0 : cost;
  }

  final s = _day(start);
  final e = _day(end);
  final totalDays = e.difference(s).inDays + 1; // estremi inclusi

  final a = s.isAfter(periodFrom) ? s : periodFrom;
  final b = e.isBefore(periodTo) ? e : periodTo;
  if (b.isBefore(a)) return 0.0;

  final days = b.difference(a).inDays + 1;
  return cost * days / totalDays;
}
