import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../data/daily_repository.dart';
import '../../models/daily_entry.dart';

/// Kuongeza rekodi mpya (matumizi / mapato / akiba) au kuhariri iliyopo.
class DailyEntryFormScreen extends StatefulWidget {
  final DailyEntry? existing;
  final EntryType initialType;
  const DailyEntryFormScreen({
    super.key,
    this.existing,
    this.initialType = EntryType.expense,
  });

  @override
  State<DailyEntryFormScreen> createState() => _DailyEntryFormScreenState();
}

class _DailyEntryFormScreenState extends State<DailyEntryFormScreen> {
  final _repo = DailyRepository.instance;
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _category;
  late final TextEditingController _desc;
  late EntryType _type;
  late DateTime _date;
  List<String> _suggestions = [];
  bool _saving = false;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _type = e?.type ?? widget.initialType;
    _date = e?.date ?? DateTime.now();
    _amount = TextEditingController(
        text: e == null ? '' : _plainAmount(e.amount));
    _category = TextEditingController(text: e?.category ?? '');
    _desc = TextEditingController(text: e?.description ?? '');
    _loadSuggestions();
  }

  @override
  void dispose() {
    _amount.dispose();
    _category.dispose();
    _desc.dispose();
    super.dispose();
  }

  static String _plainAmount(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  Future<void> _loadSuggestions() async {
    final used = await _repo.usedCategories(_type);
    final seen = <String>{};
    final all = <String>[];
    for (final c in [...used, ..._type.defaultCategories]) {
      if (seen.add(c.toLowerCase())) all.add(c);
    }
    if (!mounted) return;
    setState(() => _suggestions = all);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final amount = parseDouble(_amount.text)!;
    setState(() => _saving = true);
    if (_isEdit) {
      await _repo.update(
        widget.existing!.id,
        type: _type,
        amount: amount,
        category: _category.text,
        description: _desc.text,
        date: _date,
      );
    } else {
      await _repo.add(
        type: _type,
        amount: amount,
        category: _category.text,
        description: _desc.text,
        date: _date,
      );
    }
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Futa rekodi hii?'),
        content: const Text('Kitendo hiki hakiwezi kurudishwa.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Hapana')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Futa')),
        ],
      ),
    );
    if (ok != true) return;
    await _repo.delete(widget.existing!.id);
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEdit ? 'Hariri rekodi' : 'Rekodi mpya'),
        actions: [
          if (_isEdit)
            IconButton(
              tooltip: 'Futa',
              icon: const Icon(Icons.delete_outline),
              onPressed: _delete,
            ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                SegmentedButton<EntryType>(
                  segments: [
                    for (final t in EntryType.values)
                      ButtonSegment(
                          value: t, label: Text(t.label), icon: Icon(t.icon)),
                  ],
                  selected: {_type},
                  onSelectionChanged: (s) {
                    setState(() => _type = s.first);
                    _loadSuggestions();
                  },
                ),
                const SizedBox(height: 18),
                TextFormField(
                  controller: _amount,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                      labelText: 'Kiasi (TZS)', prefixText: 'TZS '),
                  validator: (v) {
                    final n = parseDouble(v ?? '');
                    if (n == null || n <= 0) return 'Andika kiasi sahihi';
                    return null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _category,
                  decoration: const InputDecoration(labelText: 'Kundi'),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Andika au chagua kundi'
                      : null,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final c in _suggestions)
                      ActionChip(
                        label: Text(c),
                        onPressed: () => setState(() => _category.text = c),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _desc,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Maelezo'),
                ),
                const SizedBox(height: 14),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event),
                  title: const Text('Tarehe'),
                  subtitle: Text(fmtDate(_date)),
                  trailing: const Icon(Icons.edit_calendar),
                  onTap: _pickDate,
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.save),
                  label: Text(_saving ? 'Inahifadhi...' : 'Hifadhi'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
