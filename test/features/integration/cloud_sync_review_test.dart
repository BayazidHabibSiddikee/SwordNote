import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swordnote/features/auth/domain/authentication_adapter.dart';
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

AuthenticatedUser user(String id) => AuthenticatedUser(
  id: id,
  appMetadata: {},
);

class ReviewRepo extends CanvasRepository {
  @override
  Future<List<CanvasNote>> listNotebookSummaries({String? ownerId}) async => [];
}

class StubSync extends CloudSyncService {
  StubSync(CanvasRepository repo, this.result)
    : super.withRemote(remote: null, localRepository: repo);
  final CloudSyncResult result;
  int calls = 0, recoveries = 0;
  @override
  Future<CanvasNote> recoverCloudCopy({
    required CloudSyncResult report,
    required CloudSyncIssue issue,
    required bool isPro,
    required bool Function() current,
  }) async {
    expect(current(), isTrue);
    expect(isPro, isTrue);
    recoveries++;
    return CanvasNote(
      id: 'recovered',
      ownerUserId: report.ownerId,
      title: 'Recovered',
      strokes: [],
      createdAt: DateTime(2026),
      updatedAt: DateTime(2026),
    );
  }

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
      final events = StreamController<AuthenticatedUser?>.broadcast();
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
    'cloud recovery asks explicitly, saves once and hides on account switch',
    (t) async {
      final events = StreamController<AuthenticatedUser?>.broadcast();
      addTearDown(events.close);
      const report = CloudSyncResult(
        ownerId: 'alice',
        uploaded: 0,
        downloaded: 0,
        unchanged: 0,
        issues: [
          CloudSyncIssue(
            noteId: 'a',
            reason: CloudSyncIssueReason.bothEdited,
            localTitle: 'Local study',
            cloudTitle: 'Cloud study',
            cloudRevision: '00000000-0000-4000-8000-000000000001',
          ),
        ],
      );
      final service = StubSync(ReviewRepo(), report);
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            authUserProvider.overrideWith((_) => events.stream),
            subscriptionStatusProvider.overrideWithValue(
              const SubscriptionStatus(isPro: true),
            ),
            cloudSyncServiceProvider.overrideWithValue(service),
          ],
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
      final button = find.text('Keep cloud copy separately');
      for (var i = 0; i < 12 && button.hitTestable().evaluate().isEmpty; i++) {
        await t.drag(find.byType(ListView), const Offset(0, -300));
        await t.pumpAndSettle();
      }
      expect(button.hitTestable(), findsOneWidget);
      await t.tap(button.hitTestable());
      await t.pumpAndSettle();
      expect(find.text('Keep a separate cloud copy?'), findsOneWidget);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(service.recoveries, 0);
      await t.tap(button.hitTestable());
      await t.pumpAndSettle();
      await t.tap(find.text('Keep copy'));
      await t.pumpAndSettle();
      expect(service.recoveries, 1);
      expect(find.text('Open recovered copy'), findsOneWidget);
      expect(button, findsNothing);
      events.add(user('bob'));
      await t.pumpAndSettle();
      expect(find.text('Open recovered copy'), findsNothing);
      expect(find.textContaining('Cloud study'), findsNothing);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    },
  );

  testWidgets(
    'account switch during open recovery confirmation prevents any read or copy',
    (t) async {
      final events = StreamController<AuthenticatedUser?>.broadcast();
      addTearDown(events.close);
      const report = CloudSyncResult(
        ownerId: 'alice',
        uploaded: 0,
        downloaded: 0,
        unchanged: 0,
        issues: [
          CloudSyncIssue(
            noteId: 'a',
            reason: CloudSyncIssueReason.bothEdited,
            cloudTitle: 'Cloud study',
            cloudRevision: '00000000-0000-4000-8000-000000000001',
          ),
        ],
      );
      final service = StubSync(ReviewRepo(), report);
      await t.pumpWidget(
        ProviderScope(
          overrides: [
            authUserProvider.overrideWith((_) => events.stream),
            subscriptionStatusProvider.overrideWithValue(
              const SubscriptionStatus(isPro: true),
            ),
            cloudSyncServiceProvider.overrideWithValue(service),
          ],
          child: const MaterialApp(home: CloudSyncReviewScreen(result: report)),
        ),
      );
      events.add(user('alice'));
      await t.pumpAndSettle();
      final button = find.text('Keep cloud copy separately');
      await t.ensureVisible(button);
      await t.pumpAndSettle();
      await t.tap(button.hitTestable());
      await t.pumpAndSettle();
      expect(find.text('Keep a separate cloud copy?'), findsOneWidget);
      events.add(user('bob'));
      await t.pumpAndSettle();
      events.add(user('alice'));
      await t.pumpAndSettle();
      await t.tap(find.text('Keep copy'));
      await t.pumpAndSettle();
      expect(service.recoveries, 0);
      expect(
        find.text('Account changed. Sync review is no longer available.'),
        findsOneWidget,
      );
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
      final events = StreamController<AuthenticatedUser?>.broadcast();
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
