import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:swordnote/features/subscription/data/query_budget_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('allows five free queries and blocks the sixth', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = QueryBudgetRepository(
      await SharedPreferences.getInstance(),
      clock: () => DateTime.utc(2026, 12, 22),
    );

    for (var i = 0; i < 5; i++) {
      expect(
        await repository.tryConsume(userId: 'student', isPro: false),
        isTrue,
      );
    }
    expect(
      await repository.tryConsume(userId: 'student', isPro: false),
      isFalse,
    );
    expect(repository.remainingFor(userId: 'student', isPro: false), 0);
  });

  test('separates users and rolls the budget over each UTC month', () async {
    SharedPreferences.setMockInitialValues({});
    var now = DateTime.utc(2026, 12, 31, 23);
    final repository = QueryBudgetRepository(
      await SharedPreferences.getInstance(),
      clock: () => now,
    );

    await repository.tryConsume(userId: 'one', isPro: false);
    expect(repository.remainingFor(userId: 'two', isPro: false), 5);
    now = DateTime.utc(2027, 1, 1);
    expect(repository.remainingFor(userId: 'one', isPro: false), 5);
  });

  test('Pro access does not consume the free allowance', () async {
    SharedPreferences.setMockInitialValues({});
    final repository = QueryBudgetRepository(
      await SharedPreferences.getInstance(),
      clock: () => DateTime.utc(2026, 12),
    );

    expect(await repository.tryConsume(userId: 'pro', isPro: true), isTrue);
    expect(repository.remainingFor(userId: 'pro', isPro: false), 5);
  });
}
