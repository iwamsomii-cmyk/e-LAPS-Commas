import 'package:flutter/material.dart';

enum EntryType { expense, revenue, saving }

extension EntryTypeX on EntryType {
  String get label {
    switch (this) {
      case EntryType.expense:
        return 'Matumizi';
      case EntryType.revenue:
        return 'Mapato';
      case EntryType.saving:
        return 'Akiba';
    }
  }

  IconData get icon {
    switch (this) {
      case EntryType.expense:
        return Icons.arrow_circle_up_rounded;
      case EntryType.revenue:
        return Icons.arrow_circle_down_rounded;
      case EntryType.saving:
        return Icons.savings_rounded;
    }
  }

  Color get color {
    switch (this) {
      case EntryType.expense:
        return const Color(0xFFC62828);
      case EntryType.revenue:
        return const Color(0xFF0B5D3B);
      case EntryType.saving:
        return const Color(0xFF1565C0);
    }
  }

  /// Makundi ya kuchagua haraka (mtumiaji anaweza kuandika kundi lake).
  List<String> get defaultCategories {
    switch (this) {
      case EntryType.expense:
        return const [
          'Chakula',
          'Usafiri',
          'Mawasiliano',
          'Kodi / Nyumba',
          'Umeme / Maji',
          'Afya',
          'Elimu',
          'Biashara',
          'Sadaka',
          'Nyinginezo',
        ];
      case EntryType.revenue:
        return const [
          'Mauzo',
          'Mshahara',
          'Faida ya hisa',
          'Zawadi',
          'Nyinginezo',
        ];
      case EntryType.saving:
        return const [
          'Akiba ya kawaida',
          'Dharura',
          'Mradi',
          'Nyinginezo',
        ];
    }
  }
}

class DailyEntry {
  final int id;
  final EntryType type;
  final double amount;
  final String category;
  final String description;
  final DateTime date;
  final DateTime createdAt;

  const DailyEntry({
    required this.id,
    required this.type,
    required this.amount,
    required this.category,
    required this.description,
    required this.date,
    required this.createdAt,
  });

  factory DailyEntry.fromMap(Map<String, Object?> m) => DailyEntry(
        id: m['id'] as int,
        type: EntryType.values.firstWhere(
          (t) => t.name == m['entry_type'],
          orElse: () => EntryType.expense,
        ),
        amount: (m['amount'] as num).toDouble(),
        category: m['category'] as String,
        description: (m['description'] as String?) ?? '',
        date: DateTime.parse(m['entry_date'] as String),
        createdAt: DateTime.parse(m['created_at'] as String),
      );
}

/// Jumla za kipindi fulani.
class DailyTotals {
  final double revenue;
  final double expense;
  final double saving;
  const DailyTotals(this.revenue, this.expense, this.saving);

  /// Baki = mapato - matumizi (akiba inaonyeshwa kando).
  double get balance => revenue - expense;
}

class CategoryTotal {
  final String category;
  final double total;
  const CategoryTotal(this.category, this.total);
}
