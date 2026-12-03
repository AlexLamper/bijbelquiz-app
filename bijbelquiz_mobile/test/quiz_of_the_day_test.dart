import 'package:bijbelquiz_mobile/core/time/amsterdam_time.dart';
import 'package:bijbelquiz_mobile/features/quiz/data/quiz_of_the_day.dart';
import 'package:bijbelquiz_mobile/features/quiz/domain/quiz.dart';
import 'package:flutter_test/flutter_test.dart';

Quiz _quiz(String id, {bool premium = false}) => Quiz(
  id: id,
  title: 'Quiz $id',
  slug: id,
  description: '',
  image: '',
  xpReward: 50,
  isPremium: premium,
);

void main() {
  test('day number counts whole Amsterdam days since the epoch', () {
    // 1 Jan 1970 00:30 UTC is 01:30 in Amsterdam: still day 0.
    expect(
      QuizOfTheDayRepository.dayNumber(DateTime.utc(1970, 1, 1, 0, 30)),
      0,
    );
    // 26 Oct 2026 22:59 UTC is 23:59 CET: still the 26th ...
    expect(
      QuizOfTheDayRepository.dayNumber(DateTime.utc(2026, 10, 26, 22, 59)),
      20752,
    );
    // ... and one minute later it is the 27th in Amsterdam.
    expect(
      QuizOfTheDayRepository.dayNumber(DateTime.utc(2026, 10, 26, 23)),
      20753,
    );
  });

  test('day key is the Amsterdam calendar date', () {
    // Winter time (UTC+1): midnight in Amsterdam is 23:00 UTC the day before.
    expect(
      QuizOfTheDayRepository.dayKey(DateTime.utc(2026, 1, 14, 22, 59)),
      '2026-01-14',
    );
    expect(
      QuizOfTheDayRepository.dayKey(DateTime.utc(2026, 1, 14, 23)),
      '2026-01-15',
    );
    // Summer time (UTC+2): midnight is 22:00 UTC the day before.
    expect(
      QuizOfTheDayRepository.dayKey(DateTime.utc(2026, 7, 14, 21, 59)),
      '2026-07-14',
    );
    expect(
      QuizOfTheDayRepository.dayKey(DateTime.utc(2026, 7, 14, 22)),
      '2026-07-15',
    );
    // New year.
    expect(
      QuizOfTheDayRepository.dayKey(DateTime.utc(2026, 12, 31, 23)),
      '2027-01-01',
    );
  });

  test('summer time switches on the last Sundays of March and October', () {
    // 2026: 29 March and 25 October, both at 01:00 UTC.
    expect(AmsterdamTime.isSummerTime(DateTime.utc(2026, 3, 29, 0, 59)), false);
    expect(AmsterdamTime.isSummerTime(DateTime.utc(2026, 3, 29, 1)), true);
    expect(AmsterdamTime.isSummerTime(DateTime.utc(2026, 10, 25, 0, 59)), true);
    expect(AmsterdamTime.isSummerTime(DateTime.utc(2026, 10, 25, 1)), false);
  });

  test('time until Amsterdam midnight follows the offset', () {
    // 12:00 UTC in January is 13:00 local: 11 hours to go.
    expect(
      AmsterdamTime.untilMidnight(DateTime.utc(2026, 1, 14, 12)),
      const Duration(hours: 11),
    );
    // 12:00 UTC in July is 14:00 local: 10 hours to go.
    expect(
      AmsterdamTime.untilMidnight(DateTime.utc(2026, 7, 14, 12)),
      const Duration(hours: 10),
    );
    // On the day clocks go back (25 Oct 2026) the day is 25 hours long:
    // 08:00 UTC is 10:00 CEST, midnight is 23:00 UTC -> 15 hours.
    expect(
      AmsterdamTime.untilMidnight(DateTime.utc(2026, 10, 25, 8)),
      const Duration(hours: 15),
    );
    // On the day clocks go forward (29 Mar 2026) the day is 23 hours long:
    // 08:00 UTC is 10:00 CEST, midnight is 22:00 UTC -> 14 hours.
    expect(
      AmsterdamTime.untilMidnight(DateTime.utc(2026, 3, 29, 8)),
      const Duration(hours: 14),
    );
  });

  test('the catalogue fallback picks a free quiz, stable within a day', () {
    final quizzes = [_quiz('c', premium: true), _quiz('b'), _quiz('a')];
    // 02:00 and 23:00 Amsterdam time on 26 Oct 2026 (CET, UTC+1).
    final morning = pickFromCatalogue(quizzes, DateTime.utc(2026, 10, 26, 1));
    final night = pickFromCatalogue(quizzes, DateTime.utc(2026, 10, 26, 22));
    expect(morning!.id, night!.id);
    expect(morning.isPremium, isFalse);
  });

  test('the catalogue fallback moves on at Amsterdam midnight', () {
    final quizzes = [_quiz('b'), _quiz('a')];
    final before = pickFromCatalogue(quizzes, DateTime.utc(2026, 10, 26, 22));
    final after = pickFromCatalogue(quizzes, DateTime.utc(2026, 10, 26, 23));
    expect(before!.id, isNot(after!.id));
  });

  test('an empty catalogue has no quiz of the day', () {
    expect(pickFromCatalogue(const []), isNull);
  });
}
