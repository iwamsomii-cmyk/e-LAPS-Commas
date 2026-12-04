import 'package:intl/intl.dart';

final NumberFormat _int = NumberFormat('#,##0');
final NumberFormat _dec = NumberFormat('#,##0.##');
final DateFormat _date = DateFormat('dd/MM/yyyy');

String fmtInt(num v) => _int.format(v);
String fmtTzs(num v) => 'TZS ${_dec.format(v)}';
String fmtPct(num v) => '${NumberFormat('0.##').format(v)}%';
String fmtDate(DateTime d) => _date.format(d);

/// Inasoma namba iliyoandikwa na koma (mfano "250,000") -> 250000.
int? parseInt(String s) => int.tryParse(s.replaceAll(',', '').trim());
double? parseDouble(String s) => double.tryParse(s.replaceAll(',', '').trim());
