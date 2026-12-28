import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:swordnote/providers/canvas_providers.dart';
import 'package:swordnote/features/subscription/providers/subscription_providers.dart';

import '../data/cloud_sync_service.dart';
import '../domain/cloud_sync_review.dart';
import 'canvas_screen.dart';

/// Review snapshot metadata and explicitly recover an independent copy.
class CloudSyncReviewScreen extends ConsumerStatefulWidget {
  const CloudSyncReviewScreen({super.key, required this.result});
  final CloudSyncResult result;

  @override
  ConsumerState<CloudSyncReviewScreen> createState() =>
      _CloudSyncReviewScreenState();
}

class _CloudSyncReviewScreenState extends ConsumerState<CloudSyncReviewScreen> {
  bool _invalidated = false, _opening = false, _recovering = false;
  final Map<String, String> _recovered = {};
  bool get _current =>
      mounted &&
      !_invalidated &&
      ref.read(authUserProvider).asData?.value?.id == widget.result.ownerId;

  Future<void> _openLocal(String noteId) async {
    if (!_current || _opening) return;
    _opening = true;
    try {
      final note = await ref
          .read(canvasRepositoryProvider)
          .getById(noteId, ownerId: widget.result.ownerId);
      if (!mounted || !_current) return;
      if (note == null || note.ownerUserId != widget.result.ownerId) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('The local account notebook is no longer available.'),
          ),
        );
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => CanvasScreen(noteId: note.id)),
      );
    } catch (_) {
      if (mounted && _current)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open this local notebook.')),
        );
    } finally {
      _opening = false;
    }
  }

  Future<void> _recover(CloudSyncIssue issue) async {
    if (!_current || _recovering || _recovered.containsKey(issue.noteId))
      return;
    setState(() => _recovering = true);
    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          title: const Text('Keep a separate cloud copy?'),
          content: const Text(
            'Download only the reviewed cloud edition into a new notebook in this account. Neither original is changed. Local-only study data is not included. Later, if you explicitly sync account notebooks, this new copy can also upload.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Keep copy'),
            ),
          ],
        ),
      );
      if (!mounted || !_current || confirmed != true) return;
      final copy = await ref
          .read(cloudSyncServiceProvider)
          .recoverCloudCopy(
            report: widget.result,
            issue: issue,
            isPro: ref.read(subscriptionStatusProvider).isPro,
            current: () =>
                _current && ref.read(subscriptionStatusProvider).isPro,
          );
      if (!mounted || !_current) return;
      ref.invalidate(savedNotesProvider);
      setState(() => _recovered[issue.noteId] = copy.id);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Separate cloud copy saved. Both originals remain unchanged.',
          ),
        ),
      );
    } catch (_) {
      if (mounted && _current)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not keep this copy. Run sync again to review the latest version.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _recovering = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authUserProvider);
    ref.listen(authUserProvider, (_, next) {
      if (next.asData?.value?.id != widget.result.ownerId && !_invalidated) {
        setState(() => _invalidated = true);
      }
    });
    if (_invalidated || auth.asData?.value?.id != widget.result.ownerId) {
      return Scaffold(
        appBar: AppBar(title: const Text('Sync review')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(20),
            child: Text('Account changed. Sync review is no longer available.'),
          ),
        ),
      );
    }
    final report = widget.result;
    return Scaffold(
      appBar: AppBar(title: const Text('Sync review')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: report.issues.length + 1,
              itemBuilder: (context, index) {
                if (index == 0)
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${report.conflicts} items need review',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      Text(
                        '${report.uploaded} uploaded · ${report.downloaded} downloaded · ${report.guestSkipped} guest notes kept local',
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'These are snapshots of the last sync, not a live comparison. Both conflicting copies are preserved. You can inspect a local notebook or explicitly keep an available cloud edition as a separate local copy. Sync will not choose a winner automatically.',
                      ),
                      const SizedBox(height: 12),
                    ],
                  );
                final issue = report.issues[index - 1];
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          issue.reason.label,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(issue.reason.explanation),
                        if (issue.localTitle != null) ...[
                          const SizedBox(height: 8),
                          Text('Local: ${issue.localTitle}'),
                          if (issue.localUpdatedAt != null)
                            Text(
                              'Last observed: ${issue.localUpdatedAt!.toLocal()}',
                            ),
                        ],
                        if (issue.cloudTitle != null) ...[
                          const SizedBox(height: 8),
                          Text('Cloud: ${issue.cloudTitle}'),
                          if (issue.cloudUpdatedAt != null)
                            Text(
                              'Last observed: ${issue.cloudUpdatedAt!.toLocal()}',
                            ),
                        ],
                        if (issue.localTitle != null)
                          TextButton.icon(
                            onPressed: () => _openLocal(issue.noteId),
                            icon: const Icon(Icons.menu_book_outlined),
                            label: const Text('Open local notebook'),
                          ),
                        if (_recovered[issue.noteId] case final String id)
                          TextButton.icon(
                            onPressed: () => _openLocal(id),
                            icon: const Icon(Icons.menu_book_outlined),
                            label: const Text('Open recovered copy'),
                          )
                        else if (issue.cloudRevision != null)
                          TextButton.icon(
                            onPressed: _recovering
                                ? null
                                : () => _recover(issue),
                            icon: const Icon(Icons.file_copy_outlined),
                            label: const Text('Keep cloud copy separately'),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
