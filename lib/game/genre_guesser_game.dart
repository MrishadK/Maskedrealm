import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:http/http.dart' as http;

import '../services/arcade_stats_service.dart';
import '../theme/app_theme.dart';
import '../widgets/otaku_widgets.dart';

class GenreGuesserGame extends StatefulWidget {
  const GenreGuesserGame({super.key});

  @override
  State<GenreGuesserGame> createState() => _GenreGuesserGameState();
}

class _GenreGuesserGameState extends State<GenreGuesserGame> {
  static const int _totalRounds = 7;

  int _round = 0;
  int _score = 0;
  int _highScore = 0;
  int _streak = 0;
  bool _isLoading = true;
  bool _answered = false;
  bool _gameOver = false;
  bool _usedClue = false;
  String? _clueText;
  int? _selectedIndex;
  int? _correctIndex;
  String _synopsis = '';
  List<String> _options = [];
  String _feedbackMsg = '';
  bool _isCorrectFeedback = false;
  String _animeTitle = '';
  String _animePoster = '';
  String _studioClue = '';

  Timer? _advanceTimer;
  final Set<int> _usedFallback = {};

  static const List<Map<String, dynamic>> _fallback = [
    {
      'synopsis':
          'A brilliant high-school student discovers a supernatural notebook capable of ending anyone\'s life if their name is written inside. Pursued by an eccentric genius investigator, a deadly battle of wits begins.',
      'genres': ['Mystery', 'Psychological', 'Romance', 'Sports'],
      'correct': 'Psychological',
      'title': 'Death Note',
      'clue': 'Madhouse · 2006',
    },
    {
      'synopsis':
          'Humanity survives behind towering concentric walls to escape colossal humanoid creatures. When the outer gate shatters, a young soldier joins an elite reconnaissance corps.',
      'genres': ['Action', 'Comedy', 'Music', 'Slice of Life'],
      'correct': 'Action',
      'title': 'Attack on Titan',
      'clue': 'Wit Studio · 2013',
    },
    {
      'synopsis':
          'A former piano prodigy loses the ability to hear his own notes after tragedy strikes, until a free-spirited violinist bursts into his life and pulls him back onto the stage.',
      'genres': ['Horror', 'Music', 'Mecha', 'Sci-Fi'],
      'correct': 'Music',
      'title': 'Your Lie in April',
      'clue': 'A-1 Pictures · 2014',
    },
    {
      'synopsis':
          'After an elven mage defeats the Demon King alongside her party of heroes, decades fly by and she embarks on a quiet journey to understand human emotions and mortality.',
      'genres': ['Fantasy', 'Sports', 'Horror', 'Mecha'],
      'correct': 'Fantasy',
      'title': 'Frieren: Beyond Journey\'s End',
      'clue': 'Madhouse · 2023',
    },
    {
      'synopsis':
          'A master spy must assemble a fake family to infiltrate an elite academy—unaware that his adoptive daughter reads minds and his new wife is a secret assassin.',
      'genres': ['Comedy', 'Horror', 'Mecha', 'Psychological'],
      'correct': 'Comedy',
      'title': 'Spy x Family',
      'clue': 'CloverWorks · 2022',
    },
    {
      'synopsis':
          'A self-proclaimed mad scientist accidentally invents a device that sends text messages into the past, triggering dire timeline shifts he must desperately undo.',
      'genres': ['Sci-Fi', 'Sports', 'Music', 'Slice of Life'],
      'correct': 'Sci-Fi',
      'title': 'Steins;Gate',
      'clue': 'White Fox · 2011',
    },
    {
      'synopsis':
          'A short-statured volleyball fanatic refuses to let his height stop him from soaring at the net, joining forces with a prodigy setter he once swore to defeat.',
      'genres': ['Sports', 'Horror', 'Mystery', 'Fantasy'],
      'correct': 'Sports',
      'title': 'Haikyuu!!',
      'clue': 'Production I.G · 2014',
    },
    {
      'synopsis':
          'An eccentric high schooler obsessed with mysteries is dragged into solving everyday puzzles at school by an endlessly curious classmate who refuses to let any secret go.',
      'genres': ['Mystery', 'Mecha', 'Sports', 'Horror'],
      'correct': 'Mystery',
      'title': 'Hyouka',
      'clue': 'Kyoto Animation · 2012',
    },
    {
      'synopsis':
          'In an era where mechanical dolls write letters for people who cannot express their feelings, a stoic former soldier learns what the words "I love you" truly mean.',
      'genres': ['Drama', 'Sports', 'Horror', 'Comedy'],
      'correct': 'Drama',
      'title': 'Violet Evergarden',
      'clue': 'Kyoto Animation · 2018',
    },
    {
      'synopsis':
          'When three hundred ambitious young strikers are locked inside a state-of-the-art training facility, only the most ruthless egoist will earn the right to lead the national team.',
      'genres': ['Sports', 'Romance', 'Supernatural', 'Music'],
      'correct': 'Sports',
      'title': 'Blue Lock',
      'clue': 'Eight Bit · 2022',
    },
  ];

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    super.dispose();
  }

  Future<void> _init() async {
    final stats = await ArcadeStatsService.load();
    if (mounted) setState(() => _highScore = stats.genreHigh);
    _loadNextRound();
  }

  Future<void> _loadNextRound() async {
    setState(() {
      _isLoading = true;
      _answered = false;
      _selectedIndex = null;
      _correctIndex = null;
      _feedbackMsg = '';
      _clueText = null;
      _animePoster = '';
    });

    try {
      final page = Random().nextInt(6) + 1;
      const gql = '''
        query (\$page: Int) {
          Page(page: \$page, perPage: 20) {
            media(type: ANIME, isAdult: false, sort: SCORE_DESC) {
              title { english romaji }
              coverImage { large }
              genres
              seasonYear
              studios(isMain: true) { nodes { name } }
              description(asHtml: false)
            }
          }
        }
      ''';
      final response = await http
          .post(
            Uri.parse('https://graphql.anilist.co'),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'query': gql,
              'variables': {'page': page},
            }),
          )
          .timeout(const Duration(seconds: 6));

      if (response.statusCode == 200) {
        final list =
            (jsonDecode(response.body)['data']?['Page']?['media'] as List? ?? [])
              ..shuffle(Random());
        for (final item in list) {
          final genres = item['genres'] as List? ?? [];
          final synopsis = (item['description'] as String? ?? '')
              .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), ' ')
              .replaceAll(RegExp(r'<[^>]+>'), '')
              .trim();
          if (genres.isNotEmpty && synopsis.length > 75) {
            final correctGenre = genres[0].toString();
            const allGenres = [
              'Action',
              'Adventure',
              'Comedy',
              'Drama',
              'Fantasy',
              'Horror',
              'Music',
              'Mystery',
              'Psychological',
              'Romance',
              'Sci-Fi',
              'Slice of Life',
              'Sports',
              'Supernatural',
            ];
            final wrong = allGenres
                .where((g) => g != correctGenre)
                .toList()
              ..shuffle(Random());
            final opts = <String>[...wrong.take(3), correctGenre]
              ..shuffle(Random());

            final studios = (item['studios']?['nodes'] as List?)
                    ?.map((s) => s['name'].toString())
                    .join(', ') ??
                'Anime Studio';
            final year = item['seasonYear']?.toString() ?? '';
            final t = item['title'] as Map<String, dynamic>? ?? {};
            final displayTitle = (t['english'] != null &&
                    t['english'].toString().trim().isNotEmpty)
                ? t['english'].toString()
                : (t['romaji']?.toString() ?? '');

            if (!mounted) return;
            setState(() {
              _synopsis = synopsis.length > 290
                  ? '${synopsis.substring(0, 290)}...'
                  : synopsis;
              _animeTitle = displayTitle;
              _animePoster = item['coverImage']?['large']?.toString() ?? '';
              _studioClue = year.isNotEmpty ? '$studios · $year' : studios;
              _options = opts;
              _correctIndex = opts.indexOf(correctGenre);
              _isLoading = false;
            });
            return;
          }
        }
      }
    } catch (_) {}

    _useFallback();
  }

  void _useFallback() {
    if (_usedFallback.length >= _fallback.length) {
      _usedFallback.clear();
    }
    final available = List.generate(_fallback.length, (i) => i)
        .where((i) => !_usedFallback.contains(i))
        .toList()
      ..shuffle(Random());
    final idx = available.first;
    _usedFallback.add(idx);
    final item = _fallback[idx];
    final opts = List<String>.from(item['genres'] as List)..shuffle(Random());

    if (!mounted) return;
    setState(() {
      _synopsis = item['synopsis'] as String;
      _animeTitle = item['title'] as String;
      _animePoster = '';
      _studioClue = item['clue'] as String;
      _options = opts;
      _correctIndex = opts.indexOf(item['correct'] as String);
      _isLoading = false;
    });
  }

  void _revealClue() {
    if (_usedClue || _answered) return;
    HapticFeedback.selectionClick();
    setState(() {
      _usedClue = true;
      _clueText = _studioClue;
    });
  }

  void _onTapOption(int index) {
    if (_answered) return;
    final isCorrect = index == _correctIndex;
    if (isCorrect) {
      HapticFeedback.lightImpact();
      final nextStreak = _streak + 1;
      final pts = 15 + (nextStreak >= 3 ? 5 : 0);
      setState(() {
        _answered = true;
        _selectedIndex = index;
        _streak = nextStreak;
        _score += pts;
        _isCorrectFeedback = true;
        _feedbackMsg = '+$pts pts · Spot on!';
      });
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _answered = true;
        _selectedIndex = index;
        _streak = 0;
        _isCorrectFeedback = false;
        _feedbackMsg = 'Answer: ${_options[_correctIndex!]}';
      });
    }

    _advanceTimer = Timer(const Duration(milliseconds: 1700), _advance);
  }

  Future<void> _advance() async {
    if (!mounted) return;
    final nextRound = _round + 1;
    if (nextRound >= _totalRounds) {
      final best = await ArcadeStatsService.recordRun(
        highScoreKey: ArcadeStatsService.kGenreKey,
        score: _score,
      );
      if (mounted) {
        setState(() {
          _round = nextRound;
          _highScore = best;
          _gameOver = true;
        });
      }
    } else {
      setState(() => _round = nextRound);
      _loadNextRound();
    }
  }

  void _restart() {
    _advanceTimer?.cancel();
    setState(() {
      _round = 0;
      _score = 0;
      _streak = 0;
      _usedClue = false;
      _gameOver = false;
    });
    _usedFallback.clear();
    _loadNextRound();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.otaku;

    return Scaffold(
      backgroundColor: p.bg,
      appBar: AppBar(
        backgroundColor: p.bg,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: p.textPrimary),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'PLOT DETECTIVE',
          style: AppTheme.editorialFont(
            color: p.textPrimary,
            fontWeight: FontWeight.w900,
            fontSize: 17,
            letterSpacing: 1.5,
          ),
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
            ),
            child: Row(
              children: [
                Icon(Icons.star_rounded, size: 14, color: p.gold),
                const SizedBox(width: 4),
                Text(
                  '$_highScore',
                  style: AppTheme.bodyFont(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: _gameOver
          ? _buildGameOver(p)
          : _isLoading
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(
                        color: p.accent,
                        strokeWidth: 2.5,
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Loading case file...',
                        style: AppTheme.bodyFont(
                          color: p.textSecondary,
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                )
              : _buildGame(p),
    );
  }

  Widget _buildGameOver(OtakuPalette p) {
    final isPB = _score >= _highScore && _score > 0;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: p.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  color: (isPB ? p.gold : p.success).withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isPB ? Icons.emoji_events_rounded : Icons.menu_book_rounded,
                  color: isPB ? p.gold : p.success,
                  size: 38,
                ),
              ).animate().scale(duration: 450.ms, curve: Curves.easeOutBack),
              const SizedBox(height: 18),
              Text(
                isPB ? 'NEW RECORD!' : 'CASE CLOSED',
                style: AppTheme.editorialFont(
                  color: isPB ? p.gold : p.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '$_score XP',
                style: AppTheme.displayFont(
                  color: p.accent,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Best Score: $_highScore',
                style: AppTheme.bodyFont(
                  color: p.textSecondary,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: p.textPrimary,
                        side: BorderSide(color: p.border),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Arcade'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _restart,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: p.accent,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Play Again'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGame(OtakuPalette p) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Round ${_round + 1}/$_totalRounds',
                  style: AppTheme.bodyFont(
                    color: p.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (_streak >= 2) ...[
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: p.gold.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$_streak Streak',
                      style: AppTheme.bodyFont(
                        color: p.gold,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                Text(
                  '$_score pts',
                  style: AppTheme.displayFont(
                    color: p.accent,
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (_round + 1) / _totalRounds,
                minHeight: 5,
                backgroundColor: p.surface,
                valueColor: AlwaysStoppedAnimation(p.success),
              ),
            ),
            const SizedBox(height: 18),

            // Synopsis Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: p.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: p.success.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          'PLOT DOSSIER',
                          style: AppTheme.bodyFont(
                            color: p.success,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                          ),
                        ),
                      ),
                      const Spacer(),
                      if (!_usedClue && !_answered)
                        GestureDetector(
                          onTap: _revealClue,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: p.gold.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: p.gold.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.lightbulb_outline_rounded,
                                    size: 13, color: p.gold),
                                const SizedBox(width: 4),
                                Text(
                                  'Clue',
                                  style: AppTheme.bodyFont(
                                    color: p.gold,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (_clueText != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Studio & Era: $_clueText',
                      style: AppTheme.bodyFont(
                        color: p.gold,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    _synopsis,
                    style: AppTheme.bodyFont(
                      color: p.textPrimary,
                      fontSize: 14,
                      height: 1.6,
                    ),
                  ),
                  if (_answered) ...[
                    const SizedBox(height: 14),
                    Divider(color: p.border, height: 1),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        if (_animePoster.isNotEmpty) ...[
                          OtakuPosterImage(
                            imageUrl: _animePoster,
                            width: 38,
                            height: 52,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Source Title',
                                style: AppTheme.bodyFont(
                                  color: p.textMuted,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                _animeTitle,
                                style: AppTheme.bodyFont(
                                  color: p.textPrimary,
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ).animate().fadeIn(duration: 200.ms),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 18),

            Row(
              children: [
                Text(
                  'Identify the primary genre',
                  style: AppTheme.displayFont(
                    color: p.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                if (_feedbackMsg.isNotEmpty)
                  Text(
                    _feedbackMsg,
                    style: AppTheme.bodyFont(
                      color: _isCorrectFeedback ? p.success : p.danger,
                      fontWeight: FontWeight.w800,
                      fontSize: 12.5,
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 12),

            ...List.generate(_options.length, (i) {
              Color bg = p.card;
              Color border = p.border;
              Color letterBg = p.surface;
              Color letterFg = p.textPrimary;

              if (_answered) {
                if (i == _correctIndex) {
                  bg = p.success.withValues(alpha: 0.16);
                  border = p.success;
                  letterBg = p.success;
                  letterFg = Colors.white;
                } else if (i == _selectedIndex) {
                  bg = p.danger.withValues(alpha: 0.16);
                  border = p.danger;
                  letterBg = p.danger;
                  letterFg = Colors.white;
                }
              }

              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: OtakuPressable(
                  onTap: _answered ? null : () => _onTapOption(i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: border, width: 1.4),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            color: letterBg,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            String.fromCharCode(65 + i),
                            style: AppTheme.bodyFont(
                              color: letterFg,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            _options[i],
                            style: AppTheme.bodyFont(
                              color: p.textPrimary,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
