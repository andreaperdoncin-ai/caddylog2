import 'package:flutter_test/flutter_test.dart';

import 'package:caddylog2/utils/competenza.dart';
import 'package:caddylog2/utils/numbers.dart';

void main() {
  group('parseNumber', () {
    test('accetta virgola e punto come separatore decimale', () {
      expect(parseNumber('0,40'), 0.40);
      expect(parseNumber('0.40'), 0.40);
      expect(parseNumber('13,5'), 13.5);
      expect(parseNumber('12'), 12);
    });

    test('gestisce i separatori delle migliaia', () {
      expect(parseNumber('1.234,56'), 1234.56);
      expect(parseNumber('1,234.56'), 1234.56);
    });

    test('ignora spazi e simbolo euro', () {
      expect(parseNumber(' € 94,20 '), 94.20);
    });

    test('restituisce null per testo non valido', () {
      expect(parseNumber(''), isNull);
      expect(parseNumber('abc'), isNull);
      expect(parseNumber('1,2,3'), isNull);
    });
  });

  group('formattazione', () {
    test('fmtEur usa la virgola decimale e il punto delle migliaia', () {
      expect(fmtEur(1234.5), '€ 1.234,50');
      expect(fmtEur(914, 0), '€ 914');
    });

    test('fmtInput produce un testo che parseNumber rilegge uguale', () {
      expect(fmtInput(0.4, minDecimals: 2), '0,40');
      expect(fmtInput(13.5), '13,5');
      expect(parseNumber(fmtInput(19.962)), 19.962);
    });
  });

  group('competenza', () {
    final assicurazione = {
      'totalCost': 914.0,
      'date': DateTime(2026, 7, 3),
      'startDate': '2026-07-03T00:00:00.000',
      'endDate': '2027-07-02T00:00:00.000',
    };

    test('spalma la spesa annuale sui due anni in base ai giorni', () {
      // 3 lug - 31 dic 2026 = 182 giorni su 365
      expect(quotaCompetenzaAnno(assicurazione, 2026), closeTo(914 * 182 / 365, 0.001));
      expect(quotaCompetenzaAnno(assicurazione, 2027), closeTo(914 * 183 / 365, 0.001));
      expect(quotaCompetenzaAnno(assicurazione, 2025), 0);
      expect(quotaCompetenzaAnno(assicurazione, 2026) + quotaCompetenzaAnno(assicurazione, 2027), closeTo(914, 0.001));
    });

    test('una spesa senza periodo resta nell anno della data', () {
      final autostrada = {'totalCost': 230.0, 'date': DateTime(2026, 7, 1)};
      expect(quotaCompetenzaAnno(autostrada, 2026), 230);
      expect(quotaCompetenzaAnno(autostrada, 2025), 0);
    });
  });
}
