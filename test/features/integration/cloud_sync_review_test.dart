import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swordnote/features/auth/providers/auth_providers.dart';
import 'package:swordnote/features/canvas/data/cloud_sync_service.dart';
import 'package:swordnote/features/canvas/data/canvas_repository.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';
import 'package:swordnote/features/canvas/presentation/notes_screen.dart';
import 'package:swordnote/features/subscription/providers/subscription_providers.dart';
import 'package:swordnote/features/subscription/models/subscription_status.dart';
import 'package:swordnote/providers/canvas_providers.dart';
import 'package:swordnote/features/canvas/domain/cloud_sync_review.dart';
import 'package:swordnote/features/canvas/presentation/cloud_sync_review_screen.dart';

User user(String id) => User(
  id: id,
  appMetadata: {},
  userMetadata: {},
  aud: 'authenticated',
  createdAt: '2026-01-01',
);

class ReviewRepo extends CanvasRepository {
  @override
  Future<List<CanvasNote>> listNotebookSummaries({String? ownerId}) async => [];
}

class StubSync extends CloudSyncService {
  StubSync(CanvasRepository repo, this.result)
    : super.withRemote(remote: null, localRepository: repo);
  final CloudSyncResult result;
  int calls = 0;
  @override
  Future<CloudSyncResult> sync({required bool isPro}) async {
    calls++;
    expect(isPro, isTrue);
    return result;
  }
}

void main() {
  testWidgets(
    'saved library opens only the current account review after explicit sync confirmation',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final events = StreamController<User?>.broadcast();
      addTearDown(events.close);
      final repo = ReviewRepo();
      final service = StubSync(
        repo,
        const CloudSyncResult(
          ownerId: 'alice',
          uploaded: 0,
          downloaded: 0,
          unchanged: 0,
          issues: [
            CloudSyncIssue(
              noteId: 'a',
              reason: CloudSyncIssueReason.unknownHistory,
              localTitle: 'Alice private study',
              cloudTitle: 'Alice cloud copy',
            ),
          ],
        ),
      );
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            authUserProvider.overrideWith((_) => events.stream),
            canvasRepositoryProvider.overrideWithValue(repo),
            subscriptionStatusProvider.overrideWithValue(
              const SubscriptionStatus(isPro: true),
            ),
            cloudSyncServiceProvider.overrideWithValue(service),
          ],
          child: const MaterialApp(home: NotesScreen()),
        ),
      );
      events.add(user('alice'));
      await t.pumpAndSettle();
      final sync = find.byTooltip('Sync notes to cloud');
      await t.tap(sync);
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(service.calls, 0);
      await t.tap(sync);
      await t.pump();
      await t.pump(const Duration(milliseconds: 350));
      await t.tap(find.text('Sync account notes'));
      await t.pumpAndSettle();
      expect(service.calls, 1);
      await t.tap(find.byTooltip('Review sync conflicts'));
      await t.pumpAndSettle();
      expect(find.text('Local: Alice private study'), findsOneWidget);
      events.add(user('bob'));
      await t.pumpAndSettle();
      expect(
        find.text('Account changed. Sync review is no longer available.'),
        findsOneWidget,
      );
      await t.pageBack();
      await t.pumpAndSettle();
      expect(find.byTooltip('Review sync conflicts'), findsNothing);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'review explains each conflict and clears permanently on account change at large text',
    (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final events = StreamController<User?>.broadcast();
      addTearDown(events.close);
      const report = CloudSyncResult(
        ownerId: 'alice',
        uploaded: 1,
        downloaded: 0,
        unchanged: 1,
        guestSkipped: 2,
        issues: [
          CloudSyncIssue(
            noteId: 'secret-id-a',
            reason: CloudSyncIssueReason.bothEdited,
            localTitle: 'Alice mechanics',
            cloudTitle: 'Alice remote mechanics',
          ),
          CloudSyncIssue(
            noteId: 'secret-id-b',
            reason: CloudSyncIssueReason.localIdentityCollision,
            cloudTitle: 'Remote collision',
          ),
        ],
      );
      await t.pumpWidget(
        ProviderScope(
          overrides: [authUserProvider.overrideWith((_) => events.stream)],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const CloudSyncReviewScreen(result: report),
          ),
        ),
      );
      events.add(user('alice'));
      await t.pumpAndSettle();
      expect(find.text('2 items need review'), findsOneWidget);
      final title = find.text('Local: Alice mechanics');
      await t.scrollUntilVisible(
        title,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(title, findsOneWidget);
      expect(find.text('Cloud: Alice remote mechanics'), findsOneWidget);
      final collision = find.text('Cloud: Remote collision');
      await t.scrollUntilVisible(
        collision,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(collision, findsOneWidget);
      expect(find.textContaining('secret-id'), findsNothing);
      events.add(user('bob'));
      await t.pumpAndSettle();
      expect(
        find.text('Account changed. Sync review is no longer available.'),
        findsOneWidget,
      );
      expect(find.textContaining('Alice mechanics'), findsNothing);
      expect(find.textContaining('Remote collision'), findsNothing);
      events.add(user('alice'));
      await t.pumpAndSettle();
      expect(
        find.text('Account changed. Sync review is no longer available.'),
        findsOneWidget,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    },
  );
}
