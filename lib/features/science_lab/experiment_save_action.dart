import 'package:flutter/material.dart';

import 'experiment_snapshot.dart';

/// Shared save lifecycle for both experiment worksheets. A press captures
/// the immutable current inputs; a retry replaces stale failure feedback.
class ExperimentSaveAction extends StatefulWidget {
  const ExperimentSaveAction({
    super.key,
    required this.snapshot,
    required this.onSave,
  });
  final ExperimentSnapshot? snapshot;
  final Future<void> Function(ExperimentSnapshot) onSave;
  @override
  State<ExperimentSaveAction> createState() => _ExperimentSaveActionState();
}

class _ExperimentSaveActionState extends State<ExperimentSaveAction>
    with AutomaticKeepAliveClientMixin<ExperimentSaveAction> {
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
              content: Text('Experiment saved to notebook on this device.'),
            ),
          );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            const SnackBar(
              content: Text('Could not save experiment. Try again.'),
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
        key: const ValueKey('save-experiment-study'),
        onPressed: _saving || widget.snapshot == null ? null : _save,
        icon: const Icon(Icons.bookmark_add_outlined),
        label: Text(
          _saving ? 'Saving current values…' : 'Save experiment to notebook',
        ),
      ),
    );
  }
}
