import 'package:shared_preferences/shared_preferences.dart';

/// Keeps only the IDs a student marked for another look. Written answers stay
/// in the current practice session and are never persisted by this store.
class CurriculumPracticeProgress {
  CurriculumPracticeProgress(this._loadPreferences);

  static const _reviewIdsKey = 'curriculum.practice.review_ids.v1';
  final Future<SharedPreferences> Function() _loadPreferences;

  Future<List<String>> loadReviewIds() async {
    final preferences = await _loadPreferences();
    return List.unmodifiable(preferences.getStringList(_reviewIdsKey) ?? []);
  }

  Future<void> rate(String exampleId, {required bool needsReview}) async {
    final preferences = await _loadPreferences();
    final reviewIds = (preferences.getStringList(_reviewIdsKey) ?? []).toSet();
    if (needsReview) {
      reviewIds.add(exampleId);
    } else {
      reviewIds.remove(exampleId);
    }
    await preferences.setStringList(_reviewIdsKey, reviewIds.toList()..sort());
  }
}
