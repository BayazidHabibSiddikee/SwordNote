import '../../canvas/models/canvas_note.dart';

/// A learner-chosen excerpt. Neither the question nor the answer is generated.
class RecallExcerpt {
  const RecallExcerpt._(this.text);
  final String text;

  static const maxAnswer = 1500;
  static const maxQuestion = 300;
  static const maxCards = 500;

  factory RecallExcerpt.fromSelection(String source, int start, int end) {
    final noSelection = start == end && start >= -1 && start <= source.length;
    if (!noSelection && (start < 0 || end <= start || end > source.length)) {
      throw const FormatException('Select a valid passage first.');
    }
    final text = noSelection ? source : source.substring(start, end);
    if (text.trim().isEmpty) {
      throw const FormatException('Choose a non-empty passage.');
    }
    if (text.length > maxAnswer) {
      throw const FormatException(
        'Select a shorter passage of up to 1500 characters. Nothing was truncated.',
      );
    }
    return RecallExcerpt._(text);
  }

  CanvasFlashcard card(String question) {
    final value = CanvasFlashcard(front: question.trim(), back: text);
    validateCard(value);
    return value;
  }

  static void validateCard(CanvasFlashcard card) {
    if (card.front.trim().isEmpty ||
        card.front.length > maxQuestion ||
        card.back.trim().isEmpty ||
        card.back.length > maxAnswer) {
      throw const FormatException('Write a question and a valid passage.');
    }
  }
}
