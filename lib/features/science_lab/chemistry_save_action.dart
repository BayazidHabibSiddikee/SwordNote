import 'package:flutter/material.dart';

import 'chemistry_snapshot.dart';

/// Shared save lifecycle for both chemistry worksheets. A press captures
/// the immutable current inputs; a retry replaces stale failure feedback.
class ChemistrySaveAction extends StatefulWidget {
  const ChemistrySaveAction({
    super.key,
    required this.snapshot,
    required this.onSave,
  });
  final ChemistrySnapshot? snapshot;
  final Future<void> Function(ChemistrySnapshot) onSave;
  @override
  State<ChemistrySaveAction> createState() => _ChemistrySaveActionState();
}

class _ChemistrySaveActionState extends State<ChemistrySaveAction>
    with AutomaticKeepAliveClientMixin<ChemistrySaveAction> {
  bool _saving = false;
  @override
  bool get wantKeepAlive => _saving;

  Future<void> _save() async {
    final snapshot = widget.snapshot;
    if (_saving || snapshot == null) return;
    setState(() => _saving = true);
    updateKeepAlive();
    try {
      await widget.onSave(snapshot);
      if (mounted)
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Chemistry study saved to notebook on this device.',
              ),
            ),
          );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(
              content: Text('Could not save chemistry study. Try again.'),
            ),
          );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
        updateKeepAlive();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return PopScope(
      canPop: !_saving,
      child: FilledButton.icon(
        key: const ValueKey('save-chemistry-study'),
        onPressed: _saving || widget.snapshot == null ? null : _save,
        icon: const Icon(Icons.bookmark_add_outlined),
        label: Text(
          _saving
              ? 'Saving current values…'
              : 'Save chemistry study to notebook',
        ),
      ),
    );
  }
}
