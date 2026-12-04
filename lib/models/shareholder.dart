enum HolderType { founder, internal, external }

extension HolderTypeX on HolderType {
  String get label {
    switch (this) {
      case HolderType.founder:
        return 'Mwanzilishi';
      case HolderType.internal:
        return 'Mwanahisa wa ndani';
      case HolderType.external:
        return 'Mwekezaji wa nje';
    }
  }
}

class Shareholder {
  final int id;
  final String fullName;
  final HolderType type;
  final String phone;
  final String email;
  final String notes;
  final bool active;
  final DateTime createdAt;

  /// Hisa anazomiliki sasa (zinahesabiwa kutoka kwenye miamala).
  final int shares;

  const Shareholder({
    required this.id,
    required this.fullName,
    required this.type,
    required this.phone,
    required this.email,
    required this.notes,
    required this.active,
    required this.createdAt,
    this.shares = 0,
  });

  factory Shareholder.fromMap(Map<String, Object?> m) => Shareholder(
        id: m['id'] as int,
        fullName: m['full_name'] as String,
        type: HolderType.values.firstWhere(
          (t) => t.name == m['holder_type'],
          orElse: () => HolderType.internal,
        ),
        phone: (m['phone'] as String?) ?? '',
        email: (m['email'] as String?) ?? '',
        notes: (m['notes'] as String?) ?? '',
        active: (m['active'] as int) == 1,
        createdAt: DateTime.parse(m['created_at'] as String),
        shares: ((m['held'] as num?) ?? 0).toInt(),
      );
}

enum TxType { issue, transferIn, transferOut, buyback }

extension TxTypeX on TxType {
  String get dbValue {
    switch (this) {
      case TxType.issue:
        return 'issue';
      case TxType.transferIn:
        return 'transfer_in';
      case TxType.transferOut:
        return 'transfer_out';
      case TxType.buyback:
        return 'buyback';
    }
  }

  String get label {
    switch (this) {
      case TxType.issue:
        return 'Ametoa/Amenunua hisa mpya';
      case TxType.transferIn:
        return 'Amepokea hisa (uhamisho)';
      case TxType.transferOut:
        return 'Amehamisha hisa';
      case TxType.buyback:
        return 'Kampuni imenunua hisa';
    }
  }

  static TxType fromDb(String v) =>
      TxType.values.firstWhere((t) => t.dbValue == v, orElse: () => TxType.issue);
}

class ShareTx {
  final int id;
  final int shareholderId;
  final TxType type;

  /// Idadi ina alama: + inaongeza hisa, - inapunguza.
  final int shares;
  final double pricePerShare;
  final DateTime date;
  final String note;
  final String? counterpartyName;

  const ShareTx({
    required this.id,
    required this.shareholderId,
    required this.type,
    required this.shares,
    required this.pricePerShare,
    required this.date,
    required this.note,
    this.counterpartyName,
  });

  factory ShareTx.fromMap(Map<String, Object?> m) => ShareTx(
        id: m['id'] as int,
        shareholderId: m['shareholder_id'] as int,
        type: TxTypeX.fromDb(m['tx_type'] as String),
        shares: m['shares'] as int,
        pricePerShare: (m['price_per_share'] as num).toDouble(),
        date: DateTime.parse(m['tx_date'] as String),
        note: (m['note'] as String?) ?? '',
        counterpartyName: m['counterparty_name'] as String?,
      );
}

/// Kanuni za biashara kutoka kwenye mpango (zinaweza kubadilishwa na Admin).
class ShareRules {
  final String companyName;
  final double pricePerShare; // TZS 10
  final int totalShares; // hisa zote zilizoidhinishwa
  final int externalCap; // kikomo cha hisa za wawekezaji wa nje
  final double minInvestment; // kiwango cha chini cha uwekezaji (TZS)

  const ShareRules({
    required this.companyName,
    required this.pricePerShare,
    required this.totalShares,
    required this.externalCap,
    required this.minInvestment,
  });

  static const ShareRules defaults = ShareRules(
    companyName: 'e-LAPS',
    pricePerShare: 10,
    totalShares: 1000000,
    externalCap: 250000,
    minInvestment: 50000,
  );

  /// Idadi ndogo ya hisa kwa mwekezaji wa nje (50,000 / 10 = 5,000).
  int get minExternalShares => (minInvestment / pricePerShare).ceil();
}

class ShareStats {
  final int issued;
  final int externalHeld;
  final int holders;
  const ShareStats(this.issued, this.externalHeld, this.holders);
}

class MonthlyChange {
  final String month; // yyyy-MM
  final int totalNet;
  final int externalNet;
  const MonthlyChange(this.month, this.totalNet, this.externalNet);
}
