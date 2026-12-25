import '../../quiz/domain/quiz.dart';

const Map<String, String> _plainLetters = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ä': 'a', 'ã': 'a', //
  'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e',
  'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i',
  'ò': 'o', 'ó': 'o', 'ô': 'o', 'ö': 'o', 'õ': 'o',
  'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u',
  'ç': 'c', 'ñ': 'n',
};

final RegExp _separator = RegExp(r'[^a-z0-9]+');
final RegExp _number = RegExp(r'^\d+$');

/// Lower case without accents, "th"/"tt" read as "t" and "k" as "c", so
/// "Mattheus" finds Matteüs, "Lukas" Lucas and "Jacobus" Jakobus.
String _plain(String text) {
  final buffer = StringBuffer();
  for (final char in text.toLowerCase().split('')) {
    buffer.write(_plainLetters[char] ?? char);
  }
  return buffer
      .toString()
      .replaceAll('th', 't')
      .replaceAll('tt', 't')
      .replaceAll('k', 'c');
}

List<String> _words(String text) =>
    _plain(text).split(_separator).where((word) => word.isNotEmpty).toList();

/// The quizzes that match everything typed in [query], in their own order.
///
/// Every word has to match the title, the chapter or the category. A number
/// is a chapter and matches whole: "genesis 2" is chapter 2, not 20 or 12.
List<Quiz> searchQuizzes(List<Quiz> quizzes, String query) {
  final terms = _words(query);
  if (terms.isEmpty) return quizzes;

  return quizzes.where((quiz) {
    final words = _words(
      '${quiz.title} ${quiz.passage?.label ?? ''} ${quiz.category?.name ?? ''}',
    );
    return terms.every(
      (term) => _number.hasMatch(term)
          ? words.contains(term)
          : words.any((word) => word.contains(term)),
    );
  }).toList();
}
