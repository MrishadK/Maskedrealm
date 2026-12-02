import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../services/arcade_stats_service.dart';
import '../theme/app_theme.dart';
import '../widgets/otaku_widgets.dart';

class CharacterQuizGame extends StatefulWidget {
  const CharacterQuizGame({super.key});

  @override
  State<CharacterQuizGame> createState() => _CharacterQuizGameState();
}

class _CharacterQuizGameState extends State<CharacterQuizGame>
    with TickerProviderStateMixin {
  static const int _totalRounds = 10;
  static const int _secondsPerRound = 12;

  int _round = 0;
  int _score = 0;
  int _highScore = 0;
  int _streak = 0;
  int _timeLeft = _secondsPerRound;
  bool _answered = false;
  bool _gameOver = false;
  bool _usedFiftyFifty = false;
  Set<int> _eliminatedIndices = {};
  int? _selectedIndex;
  int? _correctIndex;
  String _feedbackMsg = '';
  bool _isCorrectFeedback = false;

  String _charName = '';
  String _charImage = '';
  List<String> _options = [];
  List<Map<String, String>> _pool = [];

  Timer? _timer;
  Timer? _advanceTimer;
  late AnimationController _timerController;

  static const List<Map<String, String>> _knownChars = [
    {'name': 'Naruto Uzumaki', 'anime': 'Naruto', 'img': 'https://cdn.myanimelist.net/images/characters/2/284121.jpg'},
    {'name': 'Monkey D. Luffy', 'anime': 'One Piece', 'img': 'https://cdn.myanimelist.net/images/characters/9/310307.jpg'},
    {'name': 'Goku', 'anime': 'Dragon Ball Z', 'img': 'https://cdn.myanimelist.net/images/characters/7/349978.jpg'},
    {'name': 'Levi Ackerman', 'anime': 'Attack on Titan', 'img': 'https://cdn.myanimelist.net/images/characters/2/241413.jpg'},
    {'name': 'Tanjiro Kamado', 'anime': 'Demon Slayer', 'img': 'https://cdn.myanimelist.net/images/characters/6/354927.jpg'},
    {'name': 'Edward Elric', 'anime': 'Fullmetal Alchemist', 'img': 'https://cdn.myanimelist.net/images/characters/6/358799.jpg'},
    {'name': 'Itachi Uchiha', 'anime': 'Naruto', 'img': 'https://cdn.myanimelist.net/images/characters/9/131317.jpg'},
    {'name': 'Eren Yeager', 'anime': 'Attack on Titan', 'img': 'https://cdn.myanimelist.net/images/characters/10/216895.jpg'},
    {'name': 'Saitama', 'anime': 'One Punch Man', 'img': 'https://cdn.myanimelist.net/images/characters/15/272528.jpg'},
    {'name': 'Rem', 'anime': 'Re:Zero', 'img': 'https://cdn.myanimelist.net/images/characters/15/261745.jpg'},
    {'name': 'Gojo Satoru', 'anime': 'Jujutsu Kaisen', 'img': 'https://cdn.myanimelist.net/images/characters/15/508579.jpg'},
    {'name': 'Yuji Itadori', 'anime': 'Jujutsu Kaisen', 'img': 'https://cdn.myanimelist.net/images/characters/6/395435.jpg'},
    {'name': 'Zoro Roronoa', 'anime': 'One Piece', 'img': 'https://cdn.myanimelist.net/images/characters/3/100534.jpg'},
    {'name': 'Mikasa Ackerman', 'anime': 'Attack on Titan', 'img': 'https://cdn.myanimelist.net/images/characters/9/215563.jpg'},
    {'name': 'Killua Zoldyck', 'anime': 'Hunter x Hunter', 'img': 'https://cdn.myanimelist.net/images/characters/7/450929.jpg'},
    {'name': 'Gon Freecss', 'anime': 'Hunter x Hunter', 'img': 'https://cdn.myanimelist.net/images/characters/11/11624.jpg'},
    {'name': 'Shoyo Hinata', 'anime': 'Haikyuu!!', 'img': 'https://cdn.myanimelist.net/images/characters/5/231013.jpg'},
    {'name': 'Kaneki Ken', 'anime': 'Tokyo Ghoul', 'img': 'https://cdn.myanimelist.net/images/characters/5/208783.jpg'},
    {'name': 'Nezuko Kamado', 'anime': 'Demon Slayer', 'img': 'https://cdn.myanimelist.net/images/characters/9/340571.jpg'},
    {'name': 'Vegeta', 'anime': 'Dragon Ball Z', 'img': 'https://cdn.myanimelist.net/images/characters/2/43166.jpg'},
    {'name': 'Light Yagami', 'anime': 'Death Note', 'img': 'https://cdn.myanimelist.net/images/characters/8/261015.jpg'},
    {'name': 'L Lawliet', 'anime': 'Death Note', 'img': 'https://cdn.myanimelist.net/images/characters/6/261031.jpg'},
    {'name': 'Spike Spiegel', 'anime': 'Cowboy Bebop', 'img': 'https://cdn.myanimelist.net/images/characters/4/50197.jpg'},
    {'name': 'Asuna Yuuki', 'anime': 'Sword Art Online', 'img': 'https://cdn.myanimelist.net/images/characters/11/174962.jpg'},
    {'name': 'Shinji Ikari', 'anime': 'Neon Genesis Evangelion', 'img': 'https://cdn.myanimelist.net/images/characters/11/173883.jpg'},
    {'name': 'Kakashi Hatake', 'anime': 'Naruto', 'img': 'https://cdn.myanimelist.net/images/characters/7/284122.jpg'},
    {'name': 'Izuku Midoriya', 'anime': 'My Hero Academia', 'img': 'https://cdn.myanimelist.net/images/characters/10/310590.jpg'},
    {'name': 'Katsuki Bakugo', 'anime': 'My Hero Academia', 'img': 'https://cdn.myanimelist.net/images/characters/2/344183.jpg'},
    {'name': 'Emilia', 'anime': 'Re:Zero', 'img': 'https://cdn.myanimelist.net/images/characters/4/331832.jpg'},
    {'name': 'Frieren', 'anime': 'Frieren: Beyond Journey\'s End', 'img': 'https://cdn.myanimelist.net/images/characters/13/519627.jpg'},
  ];

  @override
  void initState() {
    super.initState();
    _timerController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: _secondsPerRound),
    );
    _setupPool();
    _loadHighScore();
  }

  Future<void> _loadHighScore() async {
    final stats = await ArcadeStatsService.load();
    if (mounted) setState(() => _highScore = stats.quizHigh);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _advanceTimer?.cancel();
    _timerController.dispose();
    super.dispose();
  }

  void _setupPool() {
    final rng = Random();
    final shuffled = List<Map<String, String>>.from(_knownChars)..shuffle(rng);
    _pool = shuffled.take(_totalRounds).toList();
    _nextQuestion();
  }

  void _nextQuestion() {
    _timer?.cancel();
    _advanceTimer?.cancel();
    if (_round >= _totalRounds || _round >= _pool.length) {
      _endGame();
      return;
    }

    final rng = Random();
    final correct = _pool[_round];
    final correctAnime = correct['anime']!;

    final others = _knownChars
        .where((c) => c['anime'] != correctAnime)
        .map((c) => c['anime']!)
        .toSet()
        .toList()
      ..shuffle(rng);

    final options = <String>[...others.take(3), correctAnime]..shuffle(rng);
    final correctIdx = options.indexOf(correctAnime);

    setState(() {
      _charName = correct['name']!;
      _charImage = correct['img']!;
      _options = options;
      _correctIndex = correctIdx;
      _selectedIndex = null;
      _answered = false;
      _eliminatedIndices = {};
      _feedbackMsg = '';
      _timeLeft = _secondsPerRound;
    });

    _timerController
      ..reset()
      ..forward();

    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() => _timeLeft--);
      if (_timeLeft <= 0) {
        t.cancel();
        _onTimeout();
      }
    });
  }

  void _useFiftyFifty() {
    if (_usedFiftyFifty || _answered || _correctIndex == null) return;
    HapticFeedback.selectionClick();
    final wrong = List<int>.generate(_options.length, (i) => i)
        .where((i) => i != _correctIndex)
        .toList()
      ..shuffle();
    setState(() {
      _usedFiftyFifty = true;
      _eliminatedIndices = wrong.take(2).toSet();
    });
  }

  void _onTimeout() {
    if (_answered) return;
    HapticFeedback.heavyImpact();
    setState(() {
      _answered = true;
      _streak = 0;
      _isCorrectFeedback = false;
      _feedbackMsg = 'Time out! Answer: ${_options[_correctIndex!]}';
    });
    _advanceTimer = Timer(const Duration(milliseconds: 1400), _advance);
  }

  void _onTapOption(int index) {
    if (_answered || _eliminatedIndices.contains(index)) return;
    _timer?.cancel();
    _timerController.stop();

    final isCorrect = index == _correctIndex;
    if (isCorrect) {
      HapticFeedback.lightImpact();
      final nextStreak = _streak + 1;
      final multiplier = nextStreak >= 5 ? 3 : (nextStreak >= 3 ? 2 : 1);
      final pts = (10 + _timeLeft) * multiplier;
      setState(() {
        _answered = true;
        _selectedIndex = index;
        _streak = nextStreak;
        _score += pts;
        _isCorrectFeedback = true;
        _feedbackMsg = multiplier > 1
            ? '+$pts pts · x$multiplier Streak!'
            : '+$pts pts · Correct!';
      });
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _answered = true;
        _selectedIndex = index;
        _streak = 0;
        _isCorrectFeedback = false;
        _feedbackMsg = 'It was ${_options[_correctIndex!]}';
      });
    }
    _advanceTimer = Timer(const Duration(milliseconds: 1200), _advance);
  }

  void _advance() {
    if (!mounted) return;
    setState(() => _round++);
    _nextQuestion();
  }

  Future<void> _endGame() async {
    final best = await ArcadeStatsService.recordRun(
      highScoreKey: ArcadeStatsService.kQuizKey,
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
      _round = 0;
      _score = 0;
      _streak = 0;
      _usedFiftyFifty = false;
      _gameOver = false;
    });
    _setupPool();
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
          'WHO AM I?',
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
                  color: (isPB ? p.gold : p.accentSecondary)
                      .withValues(alpha: 0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isPB ? Icons.emoji_events_rounded : Icons.sports_esports_rounded,
                  color: isPB ? p.gold : p.accentSecondary,
                  size: 38,
                ),
              ).animate().scale(duration: 450.ms, curve: Curves.easeOutBack),
              const SizedBox(height: 18),
              Text(
                isPB ? 'NEW PERSONAL BEST!' : 'TRIAL COMPLETE',
                style: AppTheme.editorialFont(
                  color: isPB ? p.gold : p.textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '$_score XP earned',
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
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 26),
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
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          children: [
            // Top HUD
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
                valueColor: AlwaysStoppedAnimation(p.accentSecondary),
              ),
            ),

            const SizedBox(height: 12),

            // Timer + 50/50 row
            Row(
              children: [
                AnimatedBuilder(
                  animation: _timerController,
                  builder: (_, __) {
                    final urgent = _timeLeft <= 4;
                    return Container(
                      width: 44,
                      height: 44,
                      alignment: Alignment.center,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          CircularProgressIndicator(
                            value: 1 - _timerController.value,
                            strokeWidth: 4,
                            backgroundColor: p.surface,
                            valueColor: AlwaysStoppedAnimation(
                              urgent ? p.danger : p.accent,
                            ),
                          ),
                          Text(
                            '$_timeLeft',
                            style: AppTheme.bodyFont(
                              color: urgent ? p.danger : p.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const Spacer(),
                OutlinedButton.icon(
                  onPressed: (_usedFiftyFifty || _answered)
                      ? null
                      : _useFiftyFifty,
                  icon: Icon(
                    Icons.filter_2_rounded,
                    size: 16,
                    color: _usedFiftyFifty ? p.textMuted : p.accentSecondary,
                  ),
                  label: Text(
                    _usedFiftyFifty ? 'Used 50/50' : '50 / 50',
                    style: AppTheme.bodyFont(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: _usedFiftyFifty ? p.textMuted : p.accentSecondary,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                      color: _usedFiftyFifty ? p.border : p.accentSecondary,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            // Character Portrait
            Expanded(
              flex: 5,
              child: Center(
                child: Container(
                  width: 200,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: p.border, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: p.accentSecondary.withValues(alpha: 0.2),
                        blurRadius: 24,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: OtakuPosterImage(
                    imageUrl: _charImage,
                    borderRadius: BorderRadius.circular(22),
                    fit: BoxFit.cover,
                    alignment: Alignment.topCenter,
                  ),
                )
                    .animate(key: ValueKey('char_${_round}_$_charName'))
                    .fadeIn(duration: 240.ms)
                    .scale(begin: const Offset(0.95, 0.95)),
              ),
            ),

            const SizedBox(height: 12),

            Text(
              _charName,
              textAlign: TextAlign.center,
              style: AppTheme.displayFont(
                color: p.textPrimary,
                fontSize: 21,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 4),
            SizedBox(
              height: 22,
              child: _feedbackMsg.isNotEmpty
                  ? Text(
                      _feedbackMsg,
                      style: AppTheme.bodyFont(
                        color: _isCorrectFeedback ? p.success : p.danger,
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                    ).animate().fadeIn(duration: 180.ms)
                  : Text(
                      'Select the anime series they belong to',
                      style: AppTheme.bodyFont(
                        color: p.textSecondary,
                        fontSize: 12.5,
                      ),
                    ),
            ),

            const SizedBox(height: 12),

            // Options Grid
            Expanded(
              flex: 4,
              child: GridView.count(
                crossAxisCount: 2,
                childAspectRatio: 2.35,
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                physics: const NeverScrollableScrollPhysics(),
                children: List.generate(_options.length, (i) {
                  final eliminated = _eliminatedIndices.contains(i);
                  Color bg = p.card;
                  Color border = p.border;
                  Color txt = p.textPrimary;

                  if (_answered) {
                    if (i == _correctIndex) {
                      bg = p.success.withValues(alpha: 0.2);
                      border = p.success;
                      txt = p.success;
                    } else if (i == _selectedIndex) {
                      bg = p.danger.withValues(alpha: 0.2);
                      border = p.danger;
                      txt = p.danger;
                    }
                  } else if (eliminated) {
                    bg = p.surface.withValues(alpha: 0.4);
                    txt = p.textMuted.withValues(alpha: 0.35);
                  }

                  return OtakuPressable(
                    onTap: (_answered || eliminated)
                        ? null
                        : () => _onTapOption(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: border, width: 1.4),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _options[i],
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.bodyFont(
                          color: txt,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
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
}
