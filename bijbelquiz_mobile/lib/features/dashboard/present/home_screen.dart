import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/time/amsterdam_time.dart';
import '../../../core/ui/bq.dart';
import '../../auth/present/auth_controller.dart';
import '../../profile/data/profile_model.dart';
import '../../profile/present/profile_provider.dart';
import '../../quiz/data/quiz_of_the_day.dart';
import '../../quiz/data/quiz_repository.dart';
import '../../quiz/domain/category.dart';
import '../../quiz/domain/quiz.dart';
import '../../quiz/present/library_category_request.dart';
import '../../quiz/present/library_screen.dart';
import '../../quiz/present/quiz_order.dart';
import '../../quiz/present/widgets/bible_books.dart';
import '../../quiz/present/widgets/quiz_cover.dart';
import '../../seasons/data/season_repository.dart';
import '../../seasons/domain/season.dart';

const QuizQuery _homeQuery = QuizQuery(includePremium: true);

String _routeKey(Quiz quiz) => quiz.slug.isNotEmpty ? quiz.slug : quiz.id;

int _minutesFor(int questionCount) => (questionCount / 2).ceil().clamp(3, 25);

const double _gutterWidth = 20;

/// From this width the daily card and the level card sit side by side.
const double _wideBreakpoint = 700;

/// Home: header with streak and XP, the quiz of the day with the player's
/// level next to it, the last quizzes played, the two testaments, the popular
/// quizzes this player has not played yet and - when one is running - the
/// seasonal pack.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async {
    ref.invalidate(profileProvider);
    ref.invalidate(categoriesProvider);
    ref.invalidate(currentSeasonProvider);
    ref.invalidate(quizzesProvider(_homeQuery));
    ref.invalidate(quizOfTheDayProvider);
    await ref.read(quizOfTheDayProvider.future);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(profileProvider).asData?.value;
    final categories =
        ref.watch(categoriesProvider).asData?.value ?? const <Category>[];
    final quizOfTheDayAsync = ref.watch(quizOfTheDayProvider);
    final season = ref.watch(currentSeasonProvider).asData?.value;
    final isPremiumUser = profile?.isPremium ?? false;
    // Unknown for the first frame reads as signed in: the returning player is
    // the common case, and a guest card flashing at them would be wrong more
    // often than the reverse.
    final signedIn = ref.watch(hasSessionProvider).asData?.value ?? true;

    // The catalogue supplies "Populaire quizzen" and the titles for "Verder
    // spelen", and it is by far the heaviest request on this screen. It starts
    // once the daily card is settled, so it never competes with the card for
    // the connection.
    final needsCatalogue = !quizOfTheDayAsync.isLoading;
    final quizzes = needsCatalogue
        ? ref.watch(quizzesProvider(_homeQuery)).asData?.value ?? const <Quiz>[]
        : const <Quiz>[];
    final playedIds = signedIn
        ? profile?.playedQuizIds ?? const <String>{}
        : const <String>{};
    // The most played quizzes this player has not played yet.
    final popular = popularPicks(quizzes, playedIds);

    final recent = signedIn
        ? _recentEntries(profile, quizzes)
        : const <_RecentEntry>[];

    // The page has no side padding of its own: the popular strip bleeds to the
    // screen edge on purpose, everything else sits in the gutter.
    Widget gutter(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: _gutterWidth),
      child: child,
    );

    final daily = quizOfTheDayAsync.when(
      data: (quiz) {
        if (quiz == null) return const _EmptyDailyCard();
        final locked = quiz.isPremium && !isPremiumUser;
        return _DailyQuizCard(
          quiz: quiz,
          locked: locked,
          onNewDay: () => ref.invalidate(quizOfTheDayProvider),
          onPlay: () {
            if (locked) {
              context.push('/premium');
              return;
            }
            context.push('/quiz/${_routeKey(quiz)}/play');
          },
        );
      },
      loading: () => const _DailyLoadingCard(),
      error: (_, _) => _HomeErrorCard(
        onRetry: () {
          ref.invalidate(quizzesProvider(_homeQuery));
          ref.invalidate(quizOfTheDayProvider);
        },
      ),
    );
    // No level for a guest, and none to show before the profile has loaded.
    final levelProfile = signedIn ? profile : null;

    return Scaffold(
      backgroundColor: AppTheme.paper,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppTheme.lapis,
          backgroundColor: AppTheme.paperRaised,
          onRefresh: () => _refresh(ref),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(0, 16, 0, 32),
            children: [
              gutter(_HomeHeader(profile: signedIn ? profile : null)),
              const SizedBox(height: 20),
              gutter(
                _TopCards(
                  daily: daily,
                  level: levelProfile == null
                      ? null
                      : _LevelCard(profile: levelProfile),
                ),
              ),
              if (!signedIn) ...[
                const SizedBox(height: 20),
                gutter(const _GuestCard()),
              ] else if (recent.isNotEmpty) ...[
                const SizedBox(height: 20),
                gutter(
                  BqSectionHeader(
                    title: 'Verder spelen',
                    actionLabel: 'Alles',
                    onAction: () => context.go('/profile'),
                  ),
                ),
                const SizedBox(height: 10),
                gutter(
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var i = 0; i < recent.length; i++) ...[
                        if (i > 0) const SizedBox(width: 12),
                        Expanded(
                          child: _ContinueCard(
                            entry: recent[i],
                            onTap: () =>
                                context.push('/quiz/${recent[i].routeKey}'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 22),
              gutter(
                const Text('Kies een onderwerp', style: AppTheme.displaySmall),
              ),
              const SizedBox(height: 10),
              gutter(
                _TopicRow(
                  onOpen: (topic) {
                    final match = topic.matchCategory(categories);
                    ref
                        .read(libraryCategoryRequestProvider.notifier)
                        .request(match?.id ?? 'all');
                    context.go('/quizzes');
                  },
                ),
              ),
              if (popular.isNotEmpty) ...[
                const SizedBox(height: 24),
                gutter(
                  BqSectionHeader(
                    title: 'Populaire quizzen',
                    actionLabel: 'Alles',
                    onAction: () {
                      ref
                          .read(libraryCategoryRequestProvider.notifier)
                          .request('all');
                      context.go('/quizzes');
                    },
                  ),
                ),
                const SizedBox(height: 10),
                PopularQuizStrip(
                  quizzes: popular,
                  playedIds: playedIds,
                  horizontalPadding: _gutterWidth,
                  onOpen: (quiz) => context.push('/quiz/${_routeKey(quiz)}'),
                ),
              ],
              // The seasonal pack, when one is running. Absent for most of the
              // year, so it renders nothing rather than an empty section.
              if (season != null && season.hasQuizzes) ...[
                const SizedBox(height: 24),
                gutter(
                  _SeasonSection(
                    season: season,
                    onOpenQuiz: (quiz) {
                      if (quiz.isPremium && !isPremiumUser) {
                        context.push('/premium');
                        return;
                      }
                      context.push('/quiz/${quiz.routeKey}/play');
                    },
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentEntry {
  const _RecentEntry({required this.progress, this.quiz});

  final RecentProgressModel progress;
  final Quiz? quiz;

  String get routeKey {
    final q = quiz;
    if (q != null) return _routeKey(q);
    return progress.quizId;
  }
}

/// The two most recent different quizzes this account finished.
List<_RecentEntry> _recentEntries(ProfileModel? profile, List<Quiz> quizzes) {
  if (profile == null) return const [];
  final byId = {for (final q in quizzes) q.id: q};
  final seen = <String>{};
  final entries = <_RecentEntry>[];
  for (final progress in profile.recentProgress) {
    if (progress.quizId.isEmpty || !seen.add(progress.quizId)) continue;
    entries.add(_RecentEntry(progress: progress, quiz: byId[progress.quizId]));
    if (entries.length == 2) break;
  }
  return entries;
}

// ---------------------------------------------------------------------------
// Header
// ---------------------------------------------------------------------------

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.profile});

  /// Null for guests and while loading: a reeks of 0 is not this person's
  /// number, it is the absence of one, so the pills are left out.
  final ProfileModel? profile;

  static const String _flame =
      '<svg viewBox="0 0 24 24" xmlns="http://www.w3.org/2000/svg"><path fill="#D9734F" d="M12 2s5 4.5 5 10a5 5 0 0 1-10 0c0-2.5 1.5-4.2 2.5-5 0 2 1 3 2 3 0-3.5.5-6 .5-8z"/></svg>';

  @override
  Widget build(BuildContext context) {
    final p = profile;
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: [
          const Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: BqLogo(),
              ),
            ),
          ),
          if (p != null) ...[
            const SizedBox(width: 10),
            Semantics(
              label: p.streak == 1
                  ? 'Reeks van 1 dag'
                  : 'Reeks van ${p.streak} dagen',
              excludeSemantics: true,
              child: BqPill.outline(
                label: '${p.streak}',
                // A larger flame than the XP bolt, set a touch lower so it
                // sits on the number's baseline.
                icon: Transform.translate(
                  offset: const Offset(0, 2),
                  child: SvgPicture.string(_flame, width: 30, height: 30),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Semantics(
              label: '${_formatNumber(p.xp)} XP',
              excludeSemantics: true,
              child: BqPill.outline(
                label: _formatNumber(p.xp),
                icon: SvgPicture.string(BqIcons.bolt, width: 16, height: 16),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Quiz van de dag + Jouw niveau
// ---------------------------------------------------------------------------

/// The daily card and the level card. A phone stacks them; from
/// [_wideBreakpoint] up they sit side by side, two parts to one.
class _TopCards extends StatelessWidget {
  const _TopCards({required this.daily, required this.level});

  final Widget daily;
  final Widget? level;

  @override
  Widget build(BuildContext context) {
    final level = this.level;
    final wide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;
    if (level == null) return daily;
    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [daily, const SizedBox(height: 12), level],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 2, child: daily),
          const SizedBox(width: 14),
          Expanded(child: level),
        ],
      ),
    );
  }
}

class _DailyQuizCard extends StatelessWidget {
  const _DailyQuizCard({
    required this.quiz,
    required this.locked,
    required this.onPlay,
    required this.onNewDay,
  });

  final Quiz quiz;
  final bool locked;
  final VoidCallback onPlay;

  /// The Amsterdam day rolled over while the card was on screen.
  final VoidCallback onNewDay;

  static const double _coverSize = 96;

  @override
  Widget build(BuildContext context) {
    final count = quiz.questions.isNotEmpty
        ? quiz.questions.length
        : quiz.questionCount;
    final reference = (quiz.passage?.label ?? quiz.category?.name ?? 'Algemeen')
        .toUpperCase();
    final meta = [
      '$count vragen',
      '${_minutesFor(count)} min',
      if (quiz.xpReward > 0) '+${quiz.xpReward} XP',
    ].join(' · ');
    final tint = BibleBooks.tintForQuiz(
      book: quiz.passage?.book,
      category: quiz.category?.name,
    );

    return Semantics(
      container: true,
      label: 'Quiz van de dag: ${quiz.title}',
      child: BqCard(
        radius: 20,
        padding: const EdgeInsets.all(14),
        onTap: onPlay,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: _coverSize,
                  height: _coverSize,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        QuizCover(
                          imagePath: quiz.imageOrFallback,
                          thumbnailPath: quiz.thumbnail,
                          background: tint.background,
                        ),
                        if (locked)
                          Positioned(
                            right: 6,
                            bottom: 6,
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: const BoxDecoration(
                                color: AppTheme.paperRaised,
                                shape: BoxShape.circle,
                              ),
                              alignment: Alignment.center,
                              child: SvgPicture.string(
                                BqIcons.crown,
                                width: 16,
                                height: 16,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const BqPill(
                        label: 'QUIZ VAN DE DAG',
                        background: AppTheme.goldTint,
                        foreground: AppTheme.goldText,
                        height: 22,
                        fontSize: 10.5,
                      ),
                      const SizedBox(height: 7),
                      Text(
                        reference,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: AppTheme.sansFontName,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: AppTheme.lapisMutedText,
                        ),
                      ),
                      Text(
                        quiz.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: AppTheme.displayFontName,
                          fontWeight: FontWeight.w600,
                          fontSize: 20,
                          height: 24 / 20,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        meta,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: AppTheme.sansFontName,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                BqButton(
                  label: locked ? 'Ontgrendel' : 'Speel nu',
                  height: 44,
                  fontSize: 15,
                  expand: false,
                  onPressed: onPlay,
                ),
                const SizedBox(width: 12),
                Expanded(child: _DailyCountdown(onNewDay: onNewDay)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// "9u 12m" until the next Amsterdam midnight; "12m" in the last hour.
/// Rounded up to whole minutes, so it never reads "0m" while time is left.
String dailyCountdownLabel(Duration remaining) {
  final minutes = remaining.isNegative
      ? 0
      : (remaining.inMilliseconds / Duration.millisecondsPerMinute).ceil();
  final h = minutes ~/ 60;
  final m = minutes % 60;
  return h > 0 ? '${h}u ${m}m' : '${m}m';
}

/// "Nieuwe quiz over 9u 12m". Counts down to Amsterdam midnight and asks for
/// a fresh quiz when it gets there (or when the app returns from the
/// background on a later day).
class _DailyCountdown extends StatefulWidget {
  const _DailyCountdown({required this.onNewDay});

  final VoidCallback onNewDay;

  @override
  State<_DailyCountdown> createState() => _DailyCountdownState();
}

class _DailyCountdownState extends State<_DailyCountdown>
    with WidgetsBindingObserver {
  Timer? _timer;
  late Duration _remaining;
  late String _dayKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final now = DateTime.now();
    _dayKey = AmsterdamTime.dayKey(now);
    _remaining = AmsterdamTime.untilMidnight(now);
    _schedule();
  }

  /// Fires when the shown minute changes: at the next whole minute left.
  void _schedule() {
    _timer?.cancel();
    var delay = _remaining.inMilliseconds % Duration.millisecondsPerMinute;
    if (delay == 0) delay = Duration.millisecondsPerMinute;
    _timer = Timer(Duration(milliseconds: delay + 250), _refresh);
  }

  void _refresh() {
    if (!mounted) return;
    final now = DateTime.now();
    final key = AmsterdamTime.dayKey(now);
    final newDay = key != _dayKey;
    setState(() {
      _dayKey = key;
      _remaining = AmsterdamTime.untilMidnight(now);
    });
    _schedule();
    if (newDay) widget.onNewDay();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const BqIcon(BqIcons.clock, size: 15, color: AppTheme.inkMuted),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            'Nieuwe quiz over ${dailyCountdownLabel(_remaining)}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontFamily: AppTheme.sansFontName,
              fontSize: 12.5,
              height: 1.2,
              fontWeight: FontWeight.w700,
              color: AppTheme.inkMuted,
            ),
          ),
        ),
      ],
    );
  }
}

class _DailyLoadingCard extends StatelessWidget {
  const _DailyLoadingCard();

  @override
  Widget build(BuildContext context) {
    return const BqCard(
      radius: 20,
      padding: EdgeInsets.zero,
      child: SizedBox(
        height: 172,
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(
              strokeWidth: 2.6,
              color: AppTheme.lapis,
            ),
          ),
        ),
      ),
    );
  }
}

/// "Jouw niveau": ring with the level number, the title and the way to the
/// next level. Everything comes from the server's profile, so the app and the
/// site always agree on level, title and thresholds.
class _LevelCard extends StatelessWidget {
  const _LevelCard({required this.profile});

  final ProfileModel profile;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final atTop = p.nextLevelXp <= p.xp;
    final xpLine = atTop
        ? '${_formatNumber(p.xp)} XP · hoogste niveau'
        : '${_formatNumber(p.xp)} / ${_formatNumber(p.nextLevelXp)} XP'
              ' · nog ${_formatNumber(p.xpToNextLevel)}';

    return Semantics(
      container: true,
      label:
          'Jouw niveau: niveau ${p.level}, ${p.levelTitle}. '
          '${atTop ? '${_formatNumber(p.xp)} XP, hoogste niveau' : '${_formatNumber(p.xp)} van ${_formatNumber(p.nextLevelXp)} XP'}',
      excludeSemantics: true,
      child: BqCard(
        radius: 20,
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _LevelRing(value: atTop ? 1 : p.levelFraction, level: p.level),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'JOUW NIVEAU',
                        style: TextStyle(
                          fontFamily: AppTheme.sansFontName,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.6,
                          color: AppTheme.lapisMutedText,
                        ),
                      ),
                      Text(
                        p.levelTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: AppTheme.displayFontName,
                          fontWeight: FontWeight.w600,
                          fontSize: 20,
                          height: 24 / 20,
                          color: AppTheme.ink,
                        ),
                      ),
                      Text(
                        xpLine,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: AppTheme.sansFontName,
                          fontSize: 13,
                          height: 1.25,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _LevelStat(
                    icon: SvgPicture.string(
                      BqIcons.flame,
                      width: 18,
                      height: 18,
                    ),
                    label: p.streak == 1 ? '1 dag reeks' : '${p.streak} dagen',
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _LevelStat(
                    icon: const BqIcon(
                      BqIcons.book,
                      size: 18,
                      color: AppTheme.lapis,
                    ),
                    label: p.quizzesPlayed == 1
                        ? '1 quiz'
                        : '${_formatNumber(p.quizzesPlayed)} quizzen',
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LevelStat extends StatelessWidget {
  const _LevelStat({required this.icon, required this.label});

  final Widget icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: AppTheme.paperSunken,
        borderRadius: BorderRadius.circular(AppTheme.radiusPill),
      ),
      child: Row(
        children: [
          icon,
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: AppTheme.sansFontName,
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppTheme.ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Progress ring: lapis on lapisTint, with the level number in the middle.
class _LevelRing extends StatelessWidget {
  const _LevelRing({required this.value, required this.level});

  final double value;
  final int level;
  static const double size = 68;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(
          value: value,
          color: AppTheme.lapis,
          track: AppTheme.lapisTint,
          stroke: 7,
        ),
        child: Center(
          child: Text(
            '$level',
            style: const TextStyle(
              fontFamily: AppTheme.displayFontName,
              fontWeight: FontWeight.w600,
              fontSize: 24,
              height: 1,
              color: AppTheme.lapis,
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.value,
    required this.color,
    required this.track,
    required this.stroke,
  });

  final double value;
  final Color color;
  final Color track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * 3.141592653589793, false, paint..color = track);
    final sweep = 2 * 3.141592653589793 * value.clamp(0.0, 1.0);
    if (sweep > 0) {
      // Starts at twelve o'clock and runs clockwise.
      canvas.drawArc(
        rect,
        -3.141592653589793 / 2,
        sweep,
        false,
        paint..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value ||
      old.color != color ||
      old.track != track ||
      old.stroke != stroke;
}

class _EmptyDailyCard extends StatelessWidget {
  const _EmptyDailyCard();

  @override
  Widget build(BuildContext context) {
    return const BqCard(
      child: Text(
        'Nieuwe uitdaging verschijnt zodra quizdata geladen is.',
        style: AppTheme.bodyMuted,
      ),
    );
  }
}

class _HomeErrorCard extends StatelessWidget {
  const _HomeErrorCard({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return BqCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Home kon niet laden', style: AppTheme.bodyStrong),
          const SizedBox(height: 2),
          const Text(
            'Controleer je verbinding en probeer het opnieuw.',
            style: AppTheme.caption,
          ),
          const SizedBox(height: 12),
          BqButton(
            label: 'Opnieuw proberen',
            style: BqButtonStyle.secondary,
            height: 44,
            onPressed: onRetry,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Guest
// ---------------------------------------------------------------------------

/// Guests play without an account; this is the one place Home asks them to
/// make one so their score, XP and streak are kept.
class _GuestCard extends StatelessWidget {
  const _GuestCard();

  @override
  Widget build(BuildContext context) {
    return BqCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              BqIconTile(
                size: 42,
                radius: 12,
                child: BqIcon(BqIcons.user, size: 22, color: AppTheme.lapis),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Speel gratis, zonder account',
                      style: TextStyle(
                        fontFamily: AppTheme.sansFontName,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink,
                      ),
                    ),
                    Text(
                      'Maak er een aan om je score, punten en reeks te bewaren.',
                      style: AppTheme.caption,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          BqButton(
            label: 'Voortgang bewaren',
            style: BqButtonStyle.tint,
            height: 44,
            onPressed: () => context.push('/register'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Verder spelen
// ---------------------------------------------------------------------------

class _ContinueCard extends StatelessWidget {
  const _ContinueCard({required this.entry, required this.onTap});

  final _RecentEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final quiz = entry.quiz;
    final progress = entry.progress;
    final passage = quiz?.passage;
    final categoryName = quiz?.category?.name;

    final tint = BibleBooks.tintForQuiz(
      book: passage?.book,
      category: categoryName,
    );

    final label = passage?.book ?? categoryName ?? 'Quiz';
    final total = progress.totalQuestions;
    final score = progress.score;
    final scoreText = total > 0 ? '$score/$total' : null;
    final line = passage != null
        ? [
            'Hoofdstuk ${passage.chapter}',
            if (scoreText != null) scoreText,
          ].join(' · ')
        : (scoreText != null ? '$scoreText goed' : 'Gespeeld');
    final title = progress.quizTitle.isNotEmpty
        ? progress.quizTitle
        : (quiz?.title ?? 'Quiz');

    return Semantics(
      button: true,
      onTap: onTap,
      label: total > 0 ? '$title, $score van $total goed' : title,
      excludeSemantics: true,
      child: BqCard(
        radius: 18,
        padding: const EdgeInsets.all(14),
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: tint.background,
                        borderRadius: BorderRadius.circular(
                          AppTheme.radiusPill,
                        ),
                      ),
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: AppTheme.sansFontName,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: tint.foreground,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                BqRing(
                  value: total > 0 ? score / total : 0,
                  color: tint.foreground,
                  track: const Color(0xFFE6E4DF),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: AppTheme.displayFontName,
                fontSize: 17,
                fontWeight: FontWeight.w600,
                height: 21 / 17,
                color: AppTheme.ink,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              line,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppTheme.sansFontName,
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: tint.mutedText,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Kies een onderwerp
// ---------------------------------------------------------------------------

class _Topic {
  const _Topic({
    required this.title,
    required this.subtitle,
    required this.circle,
    required this.svg,
    required this.keyword,
  });

  final String title;
  final String subtitle;
  final Color circle;
  final String svg;

  /// Matched against the category names and slugs the API returns.
  final String keyword;

  Category? matchCategory(List<Category> categories) {
    for (final c in categories) {
      if (c.name.toLowerCase().contains(keyword) ||
          c.slug.toLowerCase().contains(keyword)) {
        return c;
      }
    }
    return null;
  }
}

/// Only the two testaments: they are the only topics with quizzes behind them.
const List<_Topic> _topics = [
  _Topic(
    title: 'Oude Testament',
    subtitle: '39 boeken',
    circle: Color(0xFFDCE9DF),
    keyword: 'oude',
    svg:
        '<svg viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg"><path d="M8 60V24a12 12 0 0 1 24 0v36z" fill="#D8D2C4" stroke="#6F6758" stroke-width="2.5" stroke-linejoin="round"/><path d="M32 60V24a12 12 0 0 1 24 0v36z" fill="#E6E1D5" stroke="#6F6758" stroke-width="2.5" stroke-linejoin="round"/><path d="M14 29h12M14 35h12M14 41h12M14 47h8M38 29h12M38 35h12M38 41h12M38 47h8" stroke="#8E8676" stroke-width="2.2" stroke-linecap="round"/></svg>',
  ),
  _Topic(
    title: 'Nieuwe Testament',
    subtitle: '27 boeken',
    circle: Color(0xFFDCE4F3),
    keyword: 'nieuwe',
    svg:
        '<svg viewBox="0 0 64 64" fill="none" xmlns="http://www.w3.org/2000/svg"><circle cx="42" cy="22" r="15" fill="#F3D27A"/><path d="M0 64Q30 44 64 58V64Z" fill="#B9C7E3"/><path d="M28 8h8v13h11v8H36v31h-8V29H17v-8h11z" fill="#35548C" stroke="#263E69" stroke-width="2" stroke-linejoin="round"/></svg>',
  ),
];

/// Two slim pill tiles side by side.
class _TopicRow extends StatelessWidget {
  const _TopicRow({required this.onOpen});

  final ValueChanged<_Topic> onOpen;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < _topics.length; i++) ...[
            if (i > 0) const SizedBox(width: 10),
            Expanded(
              child: _TopicTile(
                topic: _topics[i],
                onTap: () => onOpen(_topics[i]),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TopicTile extends StatelessWidget {
  const _TopicTile({required this.topic, required this.onTap});

  final _Topic topic;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      onTap: onTap,
      label: '${topic.title}, ${topic.subtitle}',
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: BqCard(
          radius: 18,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          onTap: onTap,
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: topic.circle,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: SvgPicture.string(topic.svg, width: 26, height: 26),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Two lines at most: with large system text the title
                    // clips instead of overflowing the pill.
                    Text(
                      topic.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: AppTheme.sansFontName,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        height: 17 / 14,
                        color: AppTheme.ink,
                      ),
                    ),
                    Text(
                      topic.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: AppTheme.sansFontName,
                        fontSize: 12,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Season
// ---------------------------------------------------------------------------

/// The seasonal pack, with a real countdown to its last day.
///
/// The countdown is the point: "Nog 9 dagen" is a reason to open a quiz
/// tonight in a way that a permanent category never is.
class _SeasonSection extends StatelessWidget {
  const _SeasonSection({required this.season, required this.onOpenQuiz});

  final SeasonPack season;
  final ValueChanged<SeasonQuiz> onOpenQuiz;

  @override
  Widget build(BuildContext context) {
    final quizzes = season.quizzes.take(4).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BqSectionHeader(
          title: season.title,
          trailing: BqPill(
            label: season.countdownLabel,
            background: AppTheme.coralTint,
            foreground: AppTheme.vermilion,
          ),
        ),
        if (season.description.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(season.description, style: AppTheme.bodyMuted),
        ],
        const SizedBox(height: 10),
        BqListCard(
          children: [
            for (final quiz in quizzes)
              BqListRow(
                leading: const BqIconTile(
                  size: 36,
                  child: BqIcon(BqIcons.book, size: 18, color: AppTheme.lapis),
                ),
                title: quiz.title,
                subtitle: '${quiz.questionCount} vragen',
                trailing: quiz.isPremium
                    ? SvgPicture.string(BqIcons.crown, width: 18, height: 18)
                    : null,
                onTap: () => onOpenQuiz(quiz),
              ),
          ],
        ),
      ],
    );
  }
}

String _formatNumber(int value) {
  final isNegative = value < 0;
  final digits = value.abs().toString();
  final buffer = StringBuffer();

  for (var i = 0; i < digits.length; i++) {
    final reverseIndex = digits.length - i;
    buffer.write(digits[i]);
    if (reverseIndex > 1 && reverseIndex % 3 == 1) {
      buffer.write('.');
    }
  }

  return isNegative ? '-${buffer.toString()}' : buffer.toString();
}
