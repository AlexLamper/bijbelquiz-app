import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:bijbelquiz_mobile/core/theme/app_theme.dart';
import 'package:bijbelquiz_mobile/features/dashboard/present/home_screen.dart';
import 'package:bijbelquiz_mobile/features/auth/present/auth_controller.dart';
import 'package:bijbelquiz_mobile/features/duels/data/duels_preview.dart';
import 'package:bijbelquiz_mobile/features/duels/data/duels_repository.dart';
import 'package:bijbelquiz_mobile/features/duels/domain/duel.dart';
import 'package:bijbelquiz_mobile/features/duels/present/duels_screen.dart';
import 'package:bijbelquiz_mobile/features/leaderboard/data/leaderboard_repository.dart';
import 'package:bijbelquiz_mobile/features/leaderboard/domain/leaderboard_entry.dart';
import 'package:bijbelquiz_mobile/features/leaderboard/present/leaderboard_screen.dart';
import 'package:bijbelquiz_mobile/features/onboarding/present/onboarding_screen.dart';
import 'package:bijbelquiz_mobile/features/premium/present/premium_screen.dart';
import 'package:bijbelquiz_mobile/features/profile/data/profile_model.dart';
import 'package:bijbelquiz_mobile/features/profile/present/profile_achievements_screen.dart';
import 'package:bijbelquiz_mobile/features/profile/present/profile_provider.dart';
import 'package:bijbelquiz_mobile/features/profile/present/profile_screen.dart';
import 'package:bijbelquiz_mobile/features/quiz/data/quiz_of_the_day.dart';
import 'package:bijbelquiz_mobile/features/quiz/data/quiz_repository.dart';
import 'package:bijbelquiz_mobile/features/quiz/domain/answer.dart';
import 'package:bijbelquiz_mobile/features/quiz/domain/category.dart';
import 'package:bijbelquiz_mobile/features/quiz/domain/question.dart';
import 'package:bijbelquiz_mobile/features/quiz/domain/quiz.dart';
import 'package:bijbelquiz_mobile/features/quiz/present/library_screen.dart';
import 'package:bijbelquiz_mobile/features/quiz/present/quiz_detail_screen.dart';
import 'package:bijbelquiz_mobile/features/quiz/present/quiz_player_screen.dart';

/// Fails with the full error text (including the offending widget chain)
/// instead of the one-line summary `expect` would print.
void expectNoLayoutError(WidgetTester tester) {
  final error = tester.takeException();
  if (error == null) return;

  // Walk the element tree to name the widget whose Flex overflowed - the bare
  // FlutterError only carries the pixel count.
  final culprits = <String>[];
  for (final element in tester.allElements) {
    final render = element.renderObject;
    if (render is! RenderFlex) continue;
    if (!render.toStringShort().contains('OVERFLOWING')) continue;
    culprits.add(element.debugGetCreatorChain(10));
  }

  fail(
    'Layout error:\n$error\n\nOverflowing widget(s):\n'
    '${culprits.join('\n\n')}',
  );
}

/// Registers the real Nunito / Fredoka files with the test engine.
///
/// Without this the test engine substitutes a placeholder font whose glyphs are
/// all one em wide, which makes every string roughly twice its real width and
/// produces overflow errors that never happen on a device.
Future<void> loadAppFonts() async {
  for (final entry in const {
    'Nunito': [
      'assets/fonts/Nunito-400.ttf',
      'assets/fonts/Nunito-500.ttf',
      'assets/fonts/Nunito-600.ttf',
      'assets/fonts/Nunito-700.ttf',
      'assets/fonts/Nunito-800.ttf',
      'assets/fonts/Nunito-900.ttf',
    ],
    'Fredoka': [
      'assets/fonts/Fredoka-400.ttf',
      'assets/fonts/Fredoka-500.ttf',
      'assets/fonts/Fredoka-600.ttf',
      'assets/fonts/Fredoka-700.ttf',
    ],
  }.entries) {
    final loader = FontLoader(entry.key);
    for (final path in entry.value) {
      final bytes = await File(path).readAsBytes();
      loader.addFont(
        Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)),
      );
    }
    await loader.load();
  }
}

/// Renders the main screens at iPhone size with fake data so layout overflows
/// and render exceptions surface in CI instead of on a device.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  final categories = [
    Category(id: 'c1', name: 'Oude Testament', slug: 'oude-testament'),
    Category(id: 'c2', name: 'Nieuwe Testament', slug: 'nieuwe-testament'),
  ];

  List<Quiz> quizzes() => [
    Quiz(
      id: 'q1',
      title: 'Genesis',
      slug: 'genesis',
      description:
          'Test je kennis over het bijbelboek Genesis en de schepping.',
      difficulty: 'medium',
      categoryId: 'c1',
      category: categories[0],
      image: '/images/quizzes/img1.png',
      xpReward: 50,
      questionCount: 15,
    ),
    Quiz(
      id: 'q2',
      title: 'Het boek Spreuken',
      slug: 'het-boek-spreuken',
      description: 'Wijsheid uit Spreuken.',
      difficulty: 'hard',
      categoryId: 'c1',
      category: categories[0],
      image: '',
      xpReward: 80,
      questionCount: 20,
      isPremium: true,
    ),
    Quiz(
      id: 'q3',
      title: 'Algemene Bijbelkennis',
      slug: 'algemene-bijbelkennis',
      description: '',
      difficulty: 'easy',
      categoryId: 'c2',
      category: categories[1],
      image: '',
      xpReward: 30,
      questionCount: 10,
    ),
  ];

  final profile = ProfileModel(
    id: 'u1',
    name: 'Alex',
    email: 'alex@voorbeeld.nl',
    xp: 1240,
    level: 2,
    levelTitle: 'Lezer',
    levelProgress: 74,
    nextLevelXp: 1500,
    isPremium: false,
    streak: 4,
    bestStreak: 9,
    badges: ['first_steps'],
    quizzesPlayed: 12,
    averageScore: 80,
    recentProgress: [
      RecentProgressModel(
        quizId: 'q1',
        quizTitle: 'Genesis',
        score: 8,
        totalQuestions: 10,
        xpEarned: 40,
      ),
    ],
  );

  final leaderboard = [
    LeaderboardEntry(id: 'u9', name: 'Bas Graveland', xp: 690),
    LeaderboardEntry(id: 'u1', name: 'Alex', xp: 1240),
  ];

  /// Genesis with real questions, for the detail + player screens.
  Quiz quizWithQuestions() => Quiz(
    id: 'q1',
    title: 'Genesis',
    slug: 'genesis',
    description: 'Test je kennis over het bijbelboek Genesis en de schepping.',
    difficulty: 'medium',
    categoryId: 'c1',
    category: categories[0],
    image: '/images/quizzes/img1.png',
    xpReward: 50,
    questionCount: 2,
    questions: [
      Question(
        id: 'qq1',
        text: 'Wie schreef het boek Genesis volgens de traditie?',
        explanation:
            'De traditie schrijft de eerste vijf boeken van de Bijbel toe aan '
            'Mozes; samen heten zij de Pentateuch of de Thora.',
        bibleReference: 'Exodus 24:4',
        answers: [
          Answer(text: 'Mozes', isCorrect: true),
          Answer(text: 'Jozua', isCorrect: false),
          Answer(text: 'Abraham', isCorrect: false),
          Answer(text: 'David', isCorrect: false),
        ],
      ),
      Question(
        id: 'qq2',
        text: 'Op welke dag rustte God van al Zijn werk?',
        explanation: 'God rustte op de zevende dag en heiligde die.',
        bibleReference: 'Genesis 2:2',
        answers: [
          Answer(text: 'De zesde dag', isCorrect: false),
          Answer(text: 'De zevende dag', isCorrect: true),
        ],
      ),
    ],
  );

  Widget host(Widget child) {
    return ProviderScope(
      overrides: [
        categoriesProvider.overrideWith((ref) async => categories),
        quizzesProvider.overrideWith((ref, query) async => quizzes()),
        quizOfTheDayProvider.overrideWith(
          (ref) => Stream.value(quizzes().first),
        ),
        quizDetailProvider.overrideWith((ref, id) async => quizWithQuestions()),
        profileProvider.overrideWith((ref) async => profile),
        leaderboardProvider.overrideWith((ref) async => leaderboard),
        leaderboardByPeriodProvider.overrideWith(
          (ref, period) async => leaderboard,
        ),
      ],
      child: MaterialApp(theme: AppTheme.lightTheme, home: child),
    );
  }

  /// iPhone 14/15 logical size.
  Future<void> pumpAtPhoneSize(WidgetTester tester, Widget screen) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(screen));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  /// Scrolls the page to the bottom so lazily-built slivers are laid out too -
  /// an overflow further down the list stays invisible otherwise.
  Future<void> scrollThrough(WidgetTester tester) async {
    final list = find.byType(Scrollable).first;
    for (var i = 0; i < 12; i++) {
      await tester.drag(list, const Offset(0, -400));
      await tester.pump();
      expect(
        tester.takeException(),
        isNull,
        reason: 'layout error after scroll step $i',
      );
    }
  }

  testWidgets('home renders quizzes without layout errors', (tester) async {
    await pumpAtPhoneSize(tester, const HomeScreen());

    expect(tester.takeException(), isNull);
    expect(find.text('QUIZ VAN DE DAG'), findsOneWidget);

    await scrollThrough(tester);
    expect(find.text('Kies een onderwerp'), findsOneWidget);
  });

  testWidgets('home shows the level card and only the two testaments', (
    tester,
  ) async {
    await pumpAtPhoneSize(tester, const HomeScreen());

    expect(tester.takeException(), isNull);
    expect(find.text('JOUW NIVEAU'), findsOneWidget);
    expect(find.text('Lezer'), findsOneWidget);
    expect(find.textContaining('Nieuwe quiz over'), findsOneWidget);
    expect(find.text('Speel nu'), findsOneWidget);

    await scrollThrough(tester);
    expect(find.text('39 boeken'), findsOneWidget);
    expect(find.text('27 boeken'), findsOneWidget);
    expect(find.text('Algemeen'), findsNothing);
    expect(find.text("Thema's"), findsNothing);
  });

  testWidgets('home renders at tablet width without layout errors', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(2048, 2732);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(host(const HomeScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.takeException(), isNull);
    expect(find.text('QUIZ VAN DE DAG'), findsOneWidget);
    expect(find.text('JOUW NIVEAU'), findsOneWidget);
    await scrollThrough(tester);
  });

  test('the daily countdown reads hours and minutes, rounded up', () {
    expect(
      dailyCountdownLabel(const Duration(hours: 9, minutes: 12)),
      '9u 12m',
    );
    expect(
      dailyCountdownLabel(const Duration(hours: 9, minutes: 11, seconds: 1)),
      '9u 12m',
    );
    expect(dailyCountdownLabel(const Duration(minutes: 59)), '59m');
    expect(dailyCountdownLabel(const Duration(seconds: 5)), '1m');
    expect(dailyCountdownLabel(Duration.zero), '0m');
    expect(dailyCountdownLabel(const Duration(minutes: -3)), '0m');
  });

  testWidgets('library renders quiz cards without layout errors', (
    tester,
  ) async {
    await pumpAtPhoneSize(tester, const LibraryScreen());

    expect(tester.takeException(), isNull);
    expect(find.text('Alle quizzen'), findsOneWidget);

    await scrollThrough(tester);
    expect(find.text('Genesis'), findsWidgets);
  });

  testWidgets('profile renders without layout errors', (tester) async {
    await pumpAtPhoneSize(tester, const ProfileScreen());

    expect(tester.takeException(), isNull);
    expect(find.text('Alex'), findsWidgets);

    await scrollThrough(tester);
  });

  testWidgets('achievements renders without layout errors', (tester) async {
    await pumpAtPhoneSize(tester, const ProfileAchievementsScreen());

    expectNoLayoutError(tester);
    expect(find.text('Prestaties'), findsWidgets);
    await scrollThrough(tester);
  });

  testWidgets('leaderboard renders without layout errors', (tester) async {
    await pumpAtPhoneSize(tester, const LeaderboardScreen());

    expect(tester.takeException(), isNull);
    expect(find.text('Ranglijst'), findsOneWidget);

    await scrollThrough(tester);
    expect(find.text('Bas Graveland'), findsOneWidget);
  });

  testWidgets('premium paywall renders both plans', (tester) async {
    // No store in a test, so every price falls back to its hardcoded label -
    // which is exactly the state the per-week figures have to survive.
    await pumpAtPhoneSize(tester, const PremiumScreen());

    expectNoLayoutError(tester);
    expect(find.text('Jaarlijks'), findsOneWidget);
    expect(find.text('Maandelijks'), findsOneWidget);

    await scrollThrough(tester);
  });

  testWidgets('quiz detail renders without layout errors', (tester) async {
    await pumpAtPhoneSize(tester, const QuizDetailScreen(idOrSlug: 'genesis'));

    expect(tester.takeException(), isNull);
    expect(find.text('Genesis'), findsWidgets);
    expect(find.text('Start quiz'), findsOneWidget);

    await scrollThrough(tester);
  });

  testWidgets('quiz player renders question and answers', (tester) async {
    await pumpAtPhoneSize(tester, const QuizPlayerScreen(idOrSlug: 'genesis'));

    expectNoLayoutError(tester);
    expect(
      find.text('Wie schreef het boek Genesis volgens de traditie?'),
      findsOneWidget,
    );

    // Answer, then check the reveal + explanation layout.
    await tester.tap(find.text('Mozes'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expectNoLayoutError(tester);

    await scrollThrough(tester);
  });

  testWidgets('duels tab lists the duels of the signed-in player', (
    tester,
  ) async {
    final list = DuelList.fromJson(DuelsPreview.instance.list());
    expect(list.isEmpty, isFalse);

    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          hasSessionProvider.overrideWith((ref) async => true),
          duelListProvider.overrideWith((ref) async => list),
        ],
        child: host(const Scaffold(body: DuelsScreen())),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expectNoLayoutError(tester);
    expect(find.text('Jouw beurt'), findsOneWidget);
    expect(find.text(list.myTurn.first.opponentName), findsWidgets);
  });

  testWidgets('onboarding renders without layout errors', (tester) async {
    await pumpAtPhoneSize(tester, const OnboardingScreen());
    expect(tester.takeException(), isNull);

    expect(find.text('Hoe goed ken jij de Bijbel?'), findsOneWidget);
    await scrollThrough(tester);
    expect(find.text('Eerst spelen zonder account'), findsOneWidget);
  });
}
