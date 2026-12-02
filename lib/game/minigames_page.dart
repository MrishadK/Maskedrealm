import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../services/arcade_stats_service.dart';
import '../theme/app_theme.dart';
import '../widgets/otaku_widgets.dart';
import 'character_quiz_game.dart';
import 'genre_guesser_game.dart';
import 'ninja_strike_game.dart';
import 'title_scramble_game.dart';

class MinigamesPage extends StatefulWidget {
  const MinigamesPage({super.key});

  @override
  State<MinigamesPage> createState() => _MinigamesPageState();
}

class _MinigamesPageState extends State<MinigamesPage> {
  ArcadeStats _stats = const ArcadeStats(
    quizHigh: 0,
    scrambleHigh: 0,
    genreHigh: 0,
    purgeHigh: 0,
    totalXp: 0,
    gamesPlayed: 0,
  );

  @override
  void initState() {
    super.initState();
    _loadStats();
    ArcadeStatsService.revision.addListener(_loadStats);
  }

  @override
  void dispose() {
    ArcadeStatsService.revision.removeListener(_loadStats);
    super.dispose();
  }

  Future<void> _loadStats() async {
    final s = await ArcadeStatsService.load();
    if (mounted) setState(() => _stats = s);
  }

  void _launch(Widget page) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => page),
    ).then((_) => _loadStats());
  }

  @override
  Widget build(BuildContext context) {
    final p = context.otaku;

    final games = [
      _GameSpec(
        title: 'Curse Purge',
        subtitle: 'Swipe Katana Arcade · 60fps',
        description:
            'Slash dimensional curses mid-air with your katana blade while protecting shrine spirits.',
        tag: 'ACTION · COMBO FEVER',
        icon: Icons.bolt_rounded,
        bestScore: _stats.purgeHigh,
        page: const NinjaStrikeGame(),
      ),
      _GameSpec(
        title: 'Who Am I?',
        subtitle: 'Character Trial · 10 Rounds',
        description:
            'Identify iconic characters under pressure with streak multipliers and a 50/50 lifeline.',
        tag: 'TRIVIA · SPEED BONUS',
        icon: Icons.face_retouching_natural_rounded,
        bestScore: _stats.quizHigh,
        page: const CharacterQuizGame(),
      ),
      _GameSpec(
        title: 'Title Scramble',
        subtitle: 'Word Forge · 3 Lives',
        description:
            'Unscramble shuffled letters into legendary anime titles. Tap tiles, shuffle, or use hints.',
        tag: 'PUZZLE · STREAK',
        icon: Icons.abc_rounded,
        bestScore: _stats.scrambleHigh,
        page: const TitleScrambleGame(),
      ),
      _GameSpec(
        title: 'Plot Detective',
        subtitle: 'Synopsis Guesser · 7 Rounds',
        description:
            'Deduce the primary genre from gripping plot summaries and unlock poster reveals.',
        tag: 'DEDUCTION · CLUES',
        icon: Icons.menu_book_rounded,
        bestScore: _stats.genreHigh,
        page: const GenreGuesserGame(),
      ),
    ];

    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // Header
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ARCADE',
                      style: AppTheme.editorialFont(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: p.textPrimary,
                        letterSpacing: 2.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Challenge your anime mastery and climb the ranks',
                      style: AppTheme.bodyFont(
                        fontSize: 12,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Mastery Banner — Clean Solid Surface + Single Accent
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: p.card,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: p.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: p.accent,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.emoji_events_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Rank: ${_stats.rankTitle}',
                              style: AppTheme.displayFont(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${_stats.totalXp} Total XP · ${_stats.gamesPlayed} Runs Played',
                              style: AppTheme.bodyFont(
                                fontSize: 12,
                                color: p.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${_stats.combinedBest}',
                            style: AppTheme.displayFont(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: p.gold,
                            ),
                          ),
                          Text(
                            'Best Sum',
                            style: AppTheme.bodyFont(
                              fontSize: 10.5,
                              color: p.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.06),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 20)),

            // Game Cards
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 120),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final game = games[index];
                    return _buildGameCard(p, game, index);
                  },
                  childCount: games.length,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildGameCard(OtakuPalette p, _GameSpec game, int index) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: OtakuPressable(
        haptic: true,
        onTap: () => _launch(game.page),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: p.accent,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Icon(
                      game.icon,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          game.tag,
                          style: AppTheme.bodyFont(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: p.accent,
                            letterSpacing: 1.0,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          game.title,
                          style: AppTheme.displayFont(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: p.cardElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.border),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.star_rounded, size: 13, color: p.gold),
                        const SizedBox(width: 4),
                        Text(
                          '${game.bestScore}',
                          style: AppTheme.bodyFont(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: p.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                game.description,
                style: AppTheme.bodyFont(
                  fontSize: 13,
                  color: p.textSecondary,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      game.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.bodyFont(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: p.textMuted,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: p.accent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Play',
                          style: AppTheme.bodyFont(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.play_arrow_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ).animate().fadeIn(delay: Duration(milliseconds: 60 * index)).slideY(begin: 0.08),
    );
  }
}

class _GameSpec {
  final String title;
  final String subtitle;
  final String description;
  final String tag;
  final IconData icon;
  final int bestScore;
  final Widget page;

  const _GameSpec({
    required this.title,
    required this.subtitle,
    required this.description,
    required this.tag,
    required this.icon,
    required this.bestScore,
    required this.page,
  });
}
