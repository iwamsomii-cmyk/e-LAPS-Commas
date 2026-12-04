import 'dart:math';

import '../core/format.dart';
import '../models/shareholder.dart';

class Concentration {
  final double top1Pct;
  final double top3Pct;
  final double hhi; // 0..10000
  final String level; // Chini / Wastani / Juu
  const Concentration(this.top1Pct, this.top3Pct, this.hhi, this.level);
}

class TypeSlice {
  final HolderType type;
  final int shares;
  final double pct;
  const TypeSlice(this.type, this.shares, this.pct);
}

class TrendPoint {
  final String month;
  final int cumulative;
  const TrendPoint(this.month, this.cumulative);
}

class Forecast {
  /// null = data haitoshi kutabiri.
  final double? avgMonthlyTotal;
  final double? avgMonthlyExternal;
  final int? monthsToTotal;
  final int? monthsToExternalCap;
  final int windowMonths;
  final String note;
  const Forecast({
    this.avgMonthlyTotal,
    this.avgMonthlyExternal,
    this.monthsToTotal,
    this.monthsToExternalCap,
    required this.windowMonths,
    required this.note,
  });
}

class ScenarioRow {
  final Shareholder holder;
  final double beforePct;
  final double afterPct;
  final int afterShares;
  const ScenarioRow(this.holder, this.beforePct, this.afterPct, this.afterShares);
}

class ScenarioResult {
  final List<ScenarioRow> rows;
  final int newIssued;
  final int newExternalHeld;
  final List<String> warnings;
  const ScenarioResult(this.rows, this.newIssued, this.newExternalHeld, this.warnings);
}

/// Uchambuzi wa hisa: unatumia data iliyopo tu, hakuna kuandika kwenye database.
class ShareAnalysis {
  static int issuedOf(List<Shareholder> hs) =>
      hs.fold(0, (a, h) => a + (h.shares > 0 ? h.shares : 0));

  static Concentration concentration(List<Shareholder> hs) {
    final issued = issuedOf(hs);
    if (issued == 0) return const Concentration(0, 0, 0, 'Hakuna data');
    final pcts = hs
        .where((h) => h.shares > 0)
        .map((h) => h.shares * 100 / issued)
        .toList()
      ..sort((a, b) => b.compareTo(a));
    final top1 = pcts.first;
    final top3 = pcts.take(3).fold(0.0, (a, b) => a + b);
    final hhi = pcts.fold(0.0, (a, p) => a + p * p);
    // Viwango vya kawaida vya HHI: chini ya 1,500 chini; 1,500-2,500 wastani; zaidi ya 2,500 juu.
    final level = hhi < 1500 ? 'Chini' : (hhi <= 2500 ? 'Wastani' : 'Juu');
    return Concentration(top1, top3, hhi, level);
  }


  /// Maelezo ya tafsiri ya umiliki kwa Kiswahili (yanatumika skrinini na kwenye ripoti).
  static String interpretOwnership(
      Concentration c, int issued, ShareStats stats, ShareRules rules) {
    final b = StringBuffer();
    final used = rules.totalShares == 0 ? 0.0 : issued * 100 / rules.totalShares;
    b.write('Hisa ${fmtInt(issued)} zimetolewa kati ya ${fmtInt(rules.totalShares)} '
        'zilizoidhinishwa (${fmtPct(double.parse(used.toStringAsFixed(1)))}). ');
    if (c.top1Pct > 50) {
      b.write('Mwanahisa mmoja anamiliki zaidi ya nusu ya hisa zilizotolewa, '
          'kwa hiyo anaweza kuamua maamuzi ya kawaida peke yake. ');
    } else if (c.top1Pct > 25) {
      b.write('Mwanahisa mkubwa ana zaidi ya robo ya hisa; ushawishi wake ni mkubwa lakini si wa pekee. ');
    } else {
      b.write('Hakuna mwanahisa mwenye zaidi ya robo ya hisa; umiliki umesambaa vizuri. ');
    }
    b.write('Mkusanyiko wa umiliki ni ${c.level.toLowerCase()} kwa kipimo cha HHI. ');
    final extPct = issued == 0 ? 0.0 : stats.externalHeld * 100 / issued;
    b.write('Wawekezaji wa nje wanamiliki ${fmtPct(double.parse(extPct.toStringAsFixed(1)))} '
        'ya hisa zilizotolewa (${fmtInt(stats.externalHeld)} kati ya kikomo ${fmtInt(rules.externalCap)}).');
    return b.toString();
  }

  static List<TypeSlice> byType(List<Shareholder> hs) {
    final issued = issuedOf(hs);
    return [
      for (final t in HolderType.values)
        () {
          final sh = hs
              .where((h) => h.type == t && h.shares > 0)
              .fold(0, (a, h) => a + h.shares);
          return TypeSlice(t, sh, issued == 0 ? 0 : sh * 100 / issued);
        }(),
    ];
  }

  static List<TrendPoint> trend(List<MonthlyChange> changes) {
    var run = 0;
    return [
      for (final c in changes)
        TrendPoint(c.month, run += c.totalNet),
    ];
  }

  /// Tofauti ya miezi kati ya "yyyy-MM" mbili (b - a).
  static int _monthsBetween(String a, String b) {
    int y(String s) => int.parse(s.substring(0, 4));
    int m(String s) => int.parse(s.substring(5, 7));
    return (y(b) - y(a)) * 12 + (m(b) - m(a));
  }

  /// Utabiri rahisi (mstari): wastani wa ongezeko la kila mwezi katika miezi
  /// hadi 6 ya mwisho (miezi isiyo na muamala inahesabiwa kama 0).
  /// Inahitaji angalau miezi 3 ya historia, vinginevyo haitabiri.
  static Forecast forecast({
    required List<MonthlyChange> changes,
    required String currentMonth,
    required int issued,
    required int externalHeld,
    required ShareRules rules,
  }) {
    if (changes.isEmpty) {
      return const Forecast(
          windowMonths: 0, note: 'Hakuna miamala bado, hakuna cha kutabiri.');
    }
    final span = _monthsBetween(changes.first.month, currentMonth) + 1;
    if (span < 3) {
      return Forecast(
          windowMonths: span,
          note: 'Historia ni miezi $span tu. Inahitajika angalau miezi 3 '
              'ili utabiri uwe na maana.');
    }
    final window = min(6, span);
    var totalSum = 0;
    var extSum = 0;
    for (final c in changes) {
      if (_monthsBetween(c.month, currentMonth) < window) {
        totalSum += c.totalNet;
        extSum += c.externalNet;
      }
    }
    final avgT = totalSum / window;
    final avgE = extSum / window;
    int? toTotal;
    int? toExt;
    final left = rules.totalShares - issued;
    final extLeft = rules.externalCap - externalHeld;
    if (left <= 0) {
      toTotal = 0;
    } else if (avgT > 0) {
      toTotal = (left / avgT).ceil();
    }
    if (extLeft <= 0) {
      toExt = 0;
    } else if (avgE > 0) {
      toExt = (extLeft / avgE).ceil();
    }
    return Forecast(
      avgMonthlyTotal: avgT,
      avgMonthlyExternal: avgE,
      monthsToTotal: toTotal,
      monthsToExternalCap: toExt,
      windowMonths: window,
      note: 'Utabiri unadhani kasi ya miezi $window ya mwisho itaendelea ('
          'ni makadirio ya mstari, si uhakika).',
    );
  }

  /// "Kuiga hali": nini kitatokea tukimpa [holderId] hisa [add] mpya?
  /// Haihifadhi chochote.
  static ScenarioResult scenario({
    required List<Shareholder> holders,
    required int holderId,
    required int add,
    required ShareRules rules,
  }) {
    final issued = issuedOf(holders);
    final newIssued = issued + add;
    var ext = holders
        .where((h) => h.type == HolderType.external)
        .fold(0, (a, h) => a + h.shares);
    final target = holders.firstWhere((h) => h.id == holderId);
    if (target.type == HolderType.external) ext += add;

    final rows = <ScenarioRow>[];
    for (final h in holders) {
      final after = h.shares + (h.id == holderId ? add : 0);
      if (h.shares <= 0 && after <= 0) continue;
      rows.add(ScenarioRow(
        h,
        issued == 0 ? 0 : h.shares * 100 / issued,
        newIssued == 0 ? 0 : after * 100 / newIssued,
        after,
      ));
    }
    rows.sort((a, b) => b.afterShares.compareTo(a.afterShares));

    final w = <String>[];
    if (newIssued > rules.totalShares) {
      w.add('Hisa zingezidi jumla iliyoidhinishwa (${rules.totalShares}).');
    }
    if (ext > rules.externalCap) {
      w.add('Kikomo cha wawekezaji wa nje (${rules.externalCap}) kingezidiwa.');
    }
    if (target.type == HolderType.external &&
        add * rules.pricePerShare < rules.minInvestment) {
      w.add('Ni chini ya kiwango cha chini cha uwekezaji wa nje.');
    }
    return ScenarioResult(rows, newIssued, ext, w);
  }
}
