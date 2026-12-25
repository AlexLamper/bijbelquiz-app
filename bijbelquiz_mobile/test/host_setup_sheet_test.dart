import 'package:bijbelquiz_mobile/features/multiplayer/domain/quiz_search.dart';
import 'package:bijbelquiz_mobile/features/multiplayer/present/widgets/host_setup_sheet.dart';
import 'package:bijbelquiz_mobile/features/quiz/data/quiz_repository.dart';
import 'package:bijbelquiz_mobile/features/quiz/domain/quiz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Quiz _quiz(String book, String slug, int chapter) => Quiz(
  id: '$slug-$chapter',
  title: '$book bijbelquiz - Hoofdstuk $chapter',
  slug: '$slug-bijbelquiz-deel-$chapter',
  description: '',
  image: '',
  xpReward: 50,
  questionCount: 10,
);

final _catalogue = [
  for (var i = 1; i <= 50; i++) _quiz('Genesis', 'genesis', i),
  for (var i = 1; i <= 28; i++) _quiz('Matteüs', 'matteus', i),
  for (var i = 1; i <= 24; i++) _quiz('Lucas', 'lucas', i),
  for (var i = 1; i <= 21; i++) _quiz('Johannes', 'johannes', i),
  for (var i = 1; i <= 22; i++) _quiz('Openbaring', 'openbaring', i),
];

void main() {
  List<String> ids(String query) =>
      searchQuizzes(_catalogue, query).map((q) => q.id).toList();

  test('search reads numbers whole and ignores accents and spelling', () {
    expect(ids(''), hasLength(_catalogue.length));
    expect(ids('genesis 2'), ['genesis-2']);
    expect(ids('Mattheüs 28'), ['matteus-28']);
    expect(ids('Lukas 2'), ['lucas-2']);
    expect(ids('  openb '), hasLength(22));
    expect(ids('bestaatniet'), isEmpty);
  });

  test('the picker does not cap the catalogue', () {
    expect(multiplayerQuizQuery.limit, isNull);
  });

  testWidgets('host finds and picks a quiz past Genesis 25', (tester) async {
    tester.view.physicalSize = const Size(375, 667);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    HostSetup? result;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          quizzesProvider.overrideWith(
            (ref, query) async => query.limit == null
                ? _catalogue
                : _catalogue.take(query.limit!).toList(),
          ),
        ],
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async => result = await showHostSetupSheet(
                  context,
                  initialQuizId: 'johannes-3',
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // The quiz the host came in with is on top.
    expect(find.text('Johannes bijbelquiz - Hoofdstuk 3'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Openbaring bijbelquiz - Hoofdstuk 22'),
      600,
      scrollable: find.byType(Scrollable).last,
    );

    // With the keyboard up the results stay reachable.
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.enterText(find.byType(TextField), 'openbaring 21');
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final row = find.text('Openbaring bijbelquiz - Hoofdstuk 21');
    expect(row, findsOneWidget);
    expect(tester.getBottomLeft(row).dy, lessThan(667 - 300));

    await tester.tap(row);
    tester.view.viewInsets = FakeViewPadding.zero;
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kamer maken'));
    await tester.pumpAndSettle();
    expect(result?.quiz.id, 'openbaring-21');
  });
}
