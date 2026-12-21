import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

class QueryBudgetRepository {
  QueryBudgetRepository(this._preferences, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const freeMonthlyLimit = 5;
  static const _anonymousUser = 'anonymous';

  final SharedPreferences _preferences;
  final DateTime Function() _clock;
  Future<void> _pending = Future<void>.value();

  Future<bool> tryConsume({String? userId, required bool isPro}) async {
    if (isPro) return true;

    final previous = _pending;
    final completer = Completer<void>();
    _pending = completer.future;
    await previous;
    try {
      final key = _keyFor(userId);
      final count = _preferences.getInt(key) ?? 0;
      if (count >= freeMonthlyLimit) return false;
      await _preferences.setInt(key, count + 1);
      return true;
    } finally {
      completer.complete();
    }
  }

  int remainingFor({String? userId, required bool isPro}) => isPro
      ? freeMonthlyLimit
      : (freeMonthlyLimit - (_preferences.getInt(_keyFor(userId)) ?? 0)).clamp(
          0,
          freeMonthlyLimit,
        );

  String _keyFor(String? userId) {
    final now = _clock().toUtc();
    final month = '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final identity = userId == null ? _anonymousUser : userId;
    return 'subscription.query_count.$identity.$month';
  }
}
