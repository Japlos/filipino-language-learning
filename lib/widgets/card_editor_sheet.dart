import 'package:flutter/material.dart';

import '../models/custom_card.dart';

typedef CardText = ({String front, String back});

/// Opens the add/edit form. Returns the new text, or null if cancelled.
Future<CardText?> showCardEditor(
  BuildContext context, {
  CustomCard? existing,
}) {
  return showModalBottomSheet<CardText>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _CardEditorSheet(existing: existing),
  );
}

class _CardEditorSheet extends StatefulWidget {
  const _CardEditorSheet({this.existing});

  final CustomCard? existing;

  @override
  State<_CardEditorSheet> createState() => _CardEditorSheetState();
}

class _CardEditorSheetState extends State<_CardEditorSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _front;
  late final TextEditingController _back;

  @override
  void initState() {
    super.initState();
    _front = TextEditingController(text: widget.existing?.front);
    _back = TextEditingController(text: widget.existing?.back);
  }

  @override
  void dispose() {
    _front.dispose();
    _back.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      (value == null || value.trim().isEmpty) ? 'Please fill this in.' : null;

  void _save() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    Navigator.of(context).pop(
      (front: _front.text.trim(), back: _back.text.trim()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final editing = widget.existing != null;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                editing ? 'Edit flashcard' : 'New flashcard',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _front,
                autofocus: true,
                maxLength: 120,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Front (term or question)',
                  border: OutlineInputBorder(),
                ),
                validator: _required,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _back,
                minLines: 2,
                maxLines: 5,
                maxLength: 300,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Back (answer or definition)',
                  alignLabelWithHint: true,
                  border: OutlineInputBorder(),
                ),
                validator: _required,
              ),
              const SizedBox(height: 16),
              Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                  Expanded(
                    child: FilledButton(
                      onPressed: _save,
                      child: Text(editing ? 'Save changes' : 'Add flashcard'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}