import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swordnote/features/canvas/data/cloud_sync_service.dart';
import 'package:swordnote/features/canvas/models/canvas_note.dart';

void main() {
  test('real PostgREST adapter conditionally updates revision and inserts without upsert over an unseen row', () async {
    const owner = 'alice', revision = '00000000-0000-4000-8000-000000000001';
    final note = CanvasNote(
      id: 'note',
      ownerUserId: owner,
      title: 'Physics',
      strokes: const [],
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026, 12, 27),
    );
    final calls = <http.Request>[];
    var insertConflict = true;
    var recoveryRead = false;
    final client = SupabaseClient(
      'https://example.test',
      'test-public-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        calls.add(request);
        final headers = {'content-type': 'application/json'};
        if (request.method == 'GET') {
          expect(request.url.queryParameters['user_id'], 'eq.$owner');
          expect(
            request.url.queryParameters['select'],
            contains('sync_revision'),
          );
          if (recoveryRead) {
            expect(request.url.queryParameters['note_id'], 'eq.note');
            expect(
              request.url.queryParameters['sync_revision'],
              'eq.$revision',
            );
          }
          return http.Response(
            jsonEncode([
              {...note.toCloudRow(owner), 'sync_revision': revision},
            ]),
            200,
            headers: headers,
            request: request,
          );
        }
        if (request.method == 'PATCH') {
          expect(request.url.queryParameters['user_id'], 'eq.$owner');
          expect(request.url.queryParameters['note_id'], 'eq.note');
          expect(request.url.queryParameters['sync_revision'], 'eq.$revision');
          expect(jsonDecode(request.body)['user_id'], owner);
          return http.Response('[]', 200, headers: headers, request: request);
        }
        expect(request.method, 'POST');
        expect(
          request.headers['prefer'] ?? '',
          isNot(contains('resolution=merge-duplicates')),
        );
        if (insertConflict) {
          insertConflict = false;
          return http.Response(
            '{"code":"23505","message":"duplicate key","details":null,"hint":null}',
            409,
            headers: headers,
            request: request,
          );
        }
        return http.Response(
          '[{"note_id":"note"}]',
          201,
          headers: headers,
          request: request,
        );
      }),
    );
    addTearDown(client.dispose);
    final body = base64Url
        .encode(
          utf8.encode(
            jsonEncode({
              'exp':
                  DateTime.now()
                      .add(const Duration(hours: 1))
                      .millisecondsSinceEpoch ~/
                  1000,
              'sub': owner,
            }),
          ),
        )
        .replaceAll('=', '');
    await client.auth.setInitialSession(
      jsonEncode(
        Session(
          accessToken: 'eyJhbGciOiJIUzI1NiJ9.$body.signature',
          tokenType: 'bearer',
          refreshToken: 'fake-refresh',
          user: const User(
            id: owner,
            appMetadata: {},
            userMetadata: {},
            aud: 'authenticated',
            createdAt: '2026-01-01',
          ),
        ).toJson(),
      ),
    );
    final remote = SupabaseCloudSyncRemote(client);
    expect((await remote.listRows(owner)).single['sync_revision'], revision);
    recoveryRead = true;
    expect(
      (await remote.readVersion(owner, 'note', revision))?['note_id'],
      'note',
    );
    recoveryRead = false;
    expect(await remote.write(owner, note, revision), isFalse);
    expect(await remote.write(owner, note, null), isFalse);
    expect(await remote.write(owner, note, null), isTrue);
    final before = calls.length;
    await expectLater(remote.write('bob', note, null), throwsStateError);
    expect(calls.length, before);
    expect(calls.map((r) => r.method), ['GET', 'GET', 'PATCH', 'POST', 'POST']);
  });
}
