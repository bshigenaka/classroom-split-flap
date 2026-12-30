import 'package:flutter/material.dart';

import '../DatabaseHelper/databasehelper.dart';
import '../model/student.dart';

/// Renames a class, and closes with true once that is saved.
class RenameClassDialog extends StatefulWidget {
  const RenameClassDialog(
      {Key? key, required this.className, required this.classNames})
      : super(key: key);

  final String className;
  final List<String> classNames;

  @override
  State<RenameClassDialog> createState() => _RenameClassDialogState();
}

class _RenameClassDialogState extends State<RenameClassDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.className);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String? _validate(String? value) {
    final name = (value ?? '').trim().toLowerCase();
    if (name.isEmpty) return 'Please enter the class';
    final taken = widget.classNames
        .any((c) => c != widget.className && c.toLowerCase() == name);
    return taken ? 'Another class already has this name' : null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    await DatabaseHelper.instance
        .renameClass(widget.className, _name.text.trim());
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Rename class'),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _name,
          autofocus: true,
          maxLength: maxClassNameLength,
          decoration: const InputDecoration(labelText: 'Class'),
          validator: _validate,
          onFieldSubmitted: (_) => _save(),
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(foregroundColor: Colors.black),
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('CANCEL'),
        ),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: Colors.black),
          onPressed: _save,
          child: const Text('SAVE'),
        ),
      ],
    );
  }
}
