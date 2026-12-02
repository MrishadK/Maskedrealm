import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../services/arcade_stats_service.dart';
import '../theme/app_theme.dart';

class TitleScrambleGame extends StatefulWidget {
  const TitleScrambleGame({super.key});

  @override
  State<TitleScrambleGame> createState() => _TitleScrambleGameState();
}

class _TitleScrambleGameState extends State<TitleScrambleGame>
    with TickerProviderStateMixin {
  static const List<String> _titles = [
    'NARUTO',
    'BLEACH',
    'ONE PIECE',
    'DEATH NOTE',
    'DEMON SLAYER',
    'ATTACK ON TITAN',
    'JUJUTSU KAISEN',
    'DRAGON BALL',
    'BERSERK',
    'COWBOY BEBOP',
    'STEINS GATE',
    'HUNTER X HUNTER',
    'MY HERO ACADEMIA',
    'SWORD ART ONLINE',
    'TOKYO GHOUL',
    'HAIKYUU',
    'FAIRY TAIL',
    'BLACK CLOVER',
    'VINLAND SAGA',
    'OVERLORD',
    'VIOLET EVERGARDEN',
    'A SILENT VOICE',
    'SPIRITED AWAY',
    'AKIRA',
    'MADE IN ABYSS',
    'ERASED',
    'CHAINSAW MAN',
    'CODE GEASS',
    'GURREN LAGANN',
    'KILL LA KILL',
    'TRIGUN',
    'SAMURAI CHAMPLOO',
    'ONE PUNCH MAN',
    'TORADORA',
    'CLANNAD',
    'ANGEL BEATS',
    'BLUE LOCK',
    'FRIEREN',
    'SPY X FAMILY',
    'MOB PSYCHO',
  ];

  int _lives = 3;
  int _score = 0;
  int _highScore = 0;
  int _streak = 0;
  int _solvedCount = 0;
  bool _gameOver = false;
  bool _celebrating = false;

  late String _target; // Uppercase title with spaces preserved for word layout
  late String _cleanTarget; // Letters only (spaces removed)
  late List<String> _letters; // Scrambled non-space letters
  final List<int> _selectedIndices = []; // Indices into _letters
  final List<String> _usedTitles = [];

  late AnimationController _shakeController;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _nextWord();
    _loadHighScore();
  }

  Future<void> _loadHighScore() async {
    final stats = await ArcadeStatsService.load();
    if (mounted) setState(() => _highScore = stats.scrambleHigh);
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  void _nextWord() {
    final rng = Random();
    final available =
        _titles.where((t) => !_usedTitles.contains(t)).toList();

    if (available.isEmpty) {
      _finishGame();
      return;
    }

    final picked = available[rng.nextInt(available.length)];
    _usedTitles.add(picked);

    final clean = picked.replaceAll(' ', '');
    final chars = clean.split('');
    do {
      chars.shuffle(rng);
    } while (chars.join() == clean && chars.length > 2);

    setState(() {
      _target = picked;
      _cleanTarget = clean;
      _letters = chars;
      _selectedIndices.clear();
      _celebrating = false;
    });
  }

  void _tapPoolTile(int index) {
    if (_celebrating || _gameOver) return;
    if (_selectedIndices.contains(index)) return;
    if (_selectedIndices.length >= _cleanTarget.length) return;

    HapticFeedback.selectionClick();
    setState(() => _selectedIndices.add(index));

    if (_selectedIndices.length == _cleanTarget.length) {
      _checkAnswer();
    }
  }

  void _removePlacedAt(int slotIndex) {
    if (_celebrating || slotIndex >= _selectedIndices.length) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedIndices.removeAt(slotIndex));
  }

  void _clearPlaced() {
    if (_celebrating || _selectedIndices.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedIndices.clear());
  }

  void _shuffleRemaining() {
    if (_celebrating) return;
    HapticFeedback.selectionClick();
    final rng = Random();
    // Keep track of selected characters by mapping indices
    final selectedChars = _selectedIndices.map((i) => _letters[i]).toList();
    final remainingChars = <String>[];
    for (int i = 0; i < _letters.length; i++) {
      if (!_selectedIndices.contains(i)) {
        remainingChars.add(_letters[i]);
      }
    }
    remainingChars.shuffle(rng);

    final newLetters = <String>[...selectedChars, ...remainingChars];
    final newIndices = List<int>.generate(selectedChars.length, (i) => i);

    setState(() {
      _letters = newLetters;
      _selectedIndices
        ..clear()
        ..addAll(newIndices);
    });
  }

  void _useHint() {
    if (_celebrating || _selectedIndices.length >= _cleanTarget.length) return;
    HapticFeedback.lightImpact();

    // Find first slot whose letter doesn't match target (or next empty slot)
    int mismatchPos = 0;
    while (mismatchPos < _selectedIndices.length &&
        _letters[_selectedIndices[mismatchPos]] == _cleanTarget[mismatchPos]) {
      mismatchPos++;
    }

    if (mismatchPos < _selectedIndices.length) {
      // Truncate wrong tail back to mismatchPos
      _selectedIndices.removeRange(mismatchPos, _selectedIndices.length);
    }

    final neededChar = _cleanTarget[mismatchPos];
    int foundIdx = -1;
    for (int i = 0; i < _letters.length; i++) {
      if (!_selectedIndices.contains(i) && _letters[i] == neededChar) {
        foundIdx = i;
        break;
      }
    }

    if (foundIdx != -1) {
      setState(() {
        _score = max(0, _score - 5);
        _selectedIndices.add(foundIdx);
      });
      if (_selectedIndices.length == _cleanTarget.length) {
        _checkAnswer();
      }
    }
  }

  void _checkAnswer() {
    final assembled = _selectedIndices.map((i) => _letters[i]).join();
    if (assembled == _cleanTarget) {
      HapticFeedback.mediumImpact();
      final nextStreak = _streak + 1;
      final bonus = nextStreak >= 3 ? 10 : (nextStreak == 2 ? 5 : 0);
      setState(() {
        _score += 15 + bonus;
        _streak = nextStreak;
        _solvedCount++;
        _celebrating = true;
      });
      Future.delayed(const Duration(milliseconds: 850), () {
        if (mounted) _nextWord();
      });
    } else {
      HapticFeedback.heavyImpact();
      _shakeController.forward(from: 0);
      setState(() {
        _lives--;
        _streak = 0;
        _selectedIndices.clear();
      });
      if (_lives <= 0) {
        _finishGame();
      }
    }
  }

  Future<void> _finishGame() async {
    final best = await ArcadeStatsService.recordRun(
      highScoreKey: ArcadeStatsService.kScrambleKey,
      score: _score,
    );
    if (mounted) {
      setState(() {
        _highScore = best;
        _gameOver = true;
      });
    }
  }

  void _restart() {
    setState(() {
      _lives = 3;
      _score = 0;
      _streak = 0;
      _solvedCount = 0;
      _gameOver = false;
      _celebrating = false;
    });
    _usedTitles.clear();
    _nextWord();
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
          'TITLE SCRAMBLE',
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
      body: _gameOver ? _buildGameOver(p) : _buildGame(p),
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
                  color: (isPB ? p.gold : p.warning).withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isPB ? Icons.emoji_events_rounded : Icons.abc_rounded,
                  color: isPB ? p.gold : p.warning,
                  size: 38,
                ),
              ).animate().scale(duration: 450.ms, curve: Curves.easeOutBack),
              const SizedBox(height: 18),
              Text(
                isPB ? 'NEW RECORD!' : 'GAME OVER',
                style: AppTheme.editorialFont(
                  color: isPB ? p.gold : p.textPrimary,
                  fontSize: 24,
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
                'Solved $_solvedCount titles · Best: $_highScore',
                style: AppTheme.bodyFont(
                  color: p.textSecondary,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: p.cardElevated,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: p.border),
                ),
                child: Text(
                  'Title: $_target',
                  style: AppTheme.bodyFont(
                    color: p.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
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
    final words = _target.split(' ');
    int runningCleanIdx = 0;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          children: [
            // HUD
            Row(
              children: [
                Row(
                  children: List.generate(3, (i) {
                    final alive = i < _lives;
                    return Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: Icon(
                        alive
                            ? Icons.favorite_rounded
                            : Icons.favorite_border_rounded,
                        color: alive ? p.accent : p.textMuted.withValues(alpha: 0.35),
                        size: 24,
                      ),
                    );
                  }),
                ),
                if (_streak >= 2) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: p.gold.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$_streak Streak',
                      style: AppTheme.bodyFont(
                        color: p.gold,
                        fontSize: 11.5,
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
                    fontSize: 19,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),

            const Spacer(),

            Text(
              _celebrating ? 'SOLVED!' : 'TAP LETTERS TO SPELL THE ANIME TITLE',
              style: AppTheme.bodyFont(
                color: _celebrating ? p.success : p.textMuted,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 16),

            // Word-grouped answer slots (spaces never scrambled!)
            AnimatedBuilder(
              animation: _shakeController,
              builder: (_, child) {
                final dx = sin(_shakeController.value * pi * 6) * 8;
                return Transform.translate(offset: Offset(dx, 0), child: child);
              },
              child: Column(
                children: words.map((word) {
                  final wordWidgets = List.generate(word.length, (_) {
                    final slotIdx = runningCleanIdx++;
                    final filled = slotIdx < _selectedIndices.length;
                    final letter =
                        filled ? _letters[_selectedIndices[slotIdx]] : '';
                    return GestureDetector(
                      onTap: filled ? () => _removePlacedAt(slotIdx) : null,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: 34,
                        height: 44,
                        margin: const EdgeInsets.symmetric(
                          horizontal: 3,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _celebrating
                              ? p.success.withValues(alpha: 0.22)
                              : filled
                                  ? p.accent.withValues(alpha: 0.16)
                                  : p.card,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: _celebrating
                                ? p.success
                                : filled
                                    ? p.accent
                                    : p.border,
                            width: 1.5,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          letter,
                          style: AppTheme.displayFont(
                            color: _celebrating ? p.success : p.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    );
                  });

                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      children: wordWidgets,
                    ),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 16),

            // Action Controls
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _actionChip(
                  p,
                  Icons.clear_all_rounded,
                  'Clear',
                  _selectedIndices.isEmpty ? null : _clearPlaced,
                ),
                const SizedBox(width: 10),
                _actionChip(
                  p,
                  Icons.shuffle_rounded,
                  'Shuffle',
                  _shuffleRemaining,
                ),
                const SizedBox(width: 10),
                _actionChip(
                  p,
                  Icons.lightbulb_outline_rounded,
                  'Hint (-5)',
                  _useHint,
                  accent: p.gold,
                ),
              ],
            ),

            const Spacer(),

            // Scrambled Letter Pool
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: p.border),
              ),
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: List.generate(_letters.length, (i) {
                  final used = _selectedIndices.contains(i);
                  return GestureDetector(
                    onTap: used ? null : () => _tapPoolTile(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      width: 44,
                      height: 48,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: used ? p.surface : p.accent,
                        borderRadius: BorderRadius.circular(13),
                        border: used ? Border.all(color: p.border) : null,
                      ),
                      child: Text(
                        used ? '' : _letters[i],
                        style: AppTheme.displayFont(
                          color: Colors.white,
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionChip(
    OtakuPalette p,
    IconData icon,
    String label,
    VoidCallback? onTap, {
    Color? accent,
  }) {
    final enabled = onTap != null;
    final fg = !enabled ? p.textMuted : (accent ?? p.textPrimary);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 5),
            Text(
              label,
              style: AppTheme.bodyFont(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
