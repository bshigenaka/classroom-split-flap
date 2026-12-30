import 'package:flutter/material.dart';

import '../DatabaseHelper/databasehelper.dart';
import '../Functions/periodTime.dart';
import '../model/periods.dart';

/// Adds a period to [tabletype], or edits [existing] when it is given.
/// Closes with true once the period is saved.
class PeriodDialog extends StatefulWidget {
  const PeriodDialog({
    Key? key,
    required this.tabletype,
    required this.periodsInTable,
    this.existing,
  }) : super(key: key);

  final String tabletype;
  final List<Periods> periodsInTable;
  final Periods? existing;

  @override
  State<PeriodDialog> createState() => _PeriodDialogState();
}

class _PeriodDialogState extends State<PeriodDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name =
      TextEditingController(text: widget.existing?.period ?? '');
  late String? _time = widget.existing?.time;
  bool _timeMissing = false;
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String? _validateName(String? value) {
    final name = (value ?? '').trim();
    if (name.isEmpty) return 'Please enter the period name';
    final taken = widget.periodsInTable.any((p) =>
        p.id != widget.existing?.id &&
        p.period.trim().toLowerCase() == name.toLowerCase());
    return taken ? '${widget.tabletype} already has this period' : null;
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: parsePeriodTime(_time ?? '') ?? TimeOfDay.now(),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _time = formatPeriodTime(picked);
      _timeMissing = false;
    });
  }

  Future<void> _save() async {
    final nameOk = _formKey.currentState!.validate();
    setState(() => _timeMissing = _time == null);
    if (!nameOk || _time == null || _saving) return;

    _saving = true;
    final helper = DatabaseHelper.instance;
    final name = _name.text.trim();
    final id = widget.existing?.id;
    try {
      if (id == null) {
        await helper.insertPeriod(Periods(
                tabletype: widget.tabletype, period: name, time: _time!)
            .toMap());
      } else {
        await helper.updatePeriod(id, name, _time!);
      }
    } finally {
      _saving = false;
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.existing == null
          ? 'Add period to ${widget.tabletype}'
          : 'Edit period'),
      content: Form(
        key: _formKey,
        child: SizedBox(
          width: 300,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: _name,
                autofocus: true,
                maxLength: 20,
                decoration: const InputDecoration(labelText: 'Period name'),
                validator: _validateName,
                onFieldSubmitted: (_) => _save(),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: Colors.black),
                onPressed: _pickTime,
                icon: const Icon(Icons.access_time),
                label: Text(_time ?? 'Choose time'),
              ),
              if (_timeMissing)
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text('Please choose a time',
                      style: TextStyle(color: Colors.red, fontSize: 12)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(foregroundColor: Colors.black),
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('CANCEL'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
          ),
          onPressed: _save,
          child: const Text('SAVE'),
        ),
      ],
    );
  }
}
