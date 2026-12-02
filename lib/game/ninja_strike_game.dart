import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../services/arcade_stats_service.dart';
import '../theme/app_theme.dart';

enum _EntityKind { curse, spirit }

class _ArenaEntity {
  final int id;
  final _EntityKind kind;
  double x;
  double y;
  double vx;
  double vy;
  final double radius;
  double lifeRemaining;
  final double maxLife;
  final double seed;
  double phase = 0;

  _ArenaEntity({
    required this.id,
    required this.kind,
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.radius,
    required this.maxLife,
    required this.seed,
  }) : lifeRemaining = maxLife;
}

class _SlashPoint {
  final Offset pos;
  double age = 0;
  _SlashPoint(this.pos);
}

class _Particle {
  double x;
  double y;
  double vx;
  double vy;
  double size;
  Color color;
  double age = 0;
  final double maxAge;

  _Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.size,
    required this.color,
    required this.maxAge,
  });
}

class _FloatingText {
  double x;
  double y;
  final String text;
  final Color color;
  double age = 0;

  _FloatingText({
    required this.x,
    required this.y,
    required this.text,
    required this.color,
  });
}

class NinjaStrikeGame extends StatefulWidget {
  const NinjaStrikeGame({super.key});

  @override
  State<NinjaStrikeGame> createState() => _NinjaStrikeGameState();
}

class _NinjaStrikeGameState extends State<NinjaStrikeGame>
    with SingleTickerProviderStateMixin {
  final Random _rng = Random();
  late final Ticker _ticker;

  Duration _lastTick = Duration.zero;
  Size _arenaSize = Size.zero;

  bool _isPlaying = false;
  bool _isGameOver = false;

  int _score = 0;
  int _highScore = 0;
  int _lives = 3;
  int _combo = 0;
  int _nextId = 1;
  double _spawnCooldown = 0.7;
  double _elapsed = 0;
  double _shakeAmount = 0;

  final List<_ArenaEntity> _entities = [];
  final List<_SlashPoint> _slashTrail = [];
  final List<_Particle> _particles = [];
  final List<_FloatingText> _popups = [];
  final Set<int> _slashedIdsInStroke = {};

  bool get _isFever => _combo >= 6;

  @override
  void initState() {
    super.initState();
    _loadHigh();
    _ticker = createTicker(_onTick)..start();
  }

  Future<void> _loadHigh() async {
    final stats = await ArcadeStatsService.load();
    if (mounted) setState(() => _highScore = stats.purgeHigh);
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _startGame() {
    HapticFeedback.mediumImpact();
    setState(() {
      _isPlaying = true;
      _isGameOver = false;
      _score = 0;
      _lives = 3;
      _combo = 0;
      _elapsed = 0;
      _spawnCooldown = 0.35;
      _shakeAmount = 0;
      _entities.clear();
      _slashTrail.clear();
      _particles.clear();
      _popups.clear();
    });
  }

  Future<void> _endGame() async {
    _isPlaying = false;
    _isGameOver = true;
    final best = await ArcadeStatsService.recordRun(
      highScoreKey: ArcadeStatsService.kPurgeKey,
      score: _score,
    );
    if (mounted) {
      setState(() => _highScore = best);
    }
  }

  void _onTick(Duration elapsed) {
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }
    final dt = ((elapsed - _lastTick).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _lastTick = elapsed;

    if (!mounted) return;
    if (_arenaSize.isEmpty) return;

    bool changed = false;

    // Update slash trail
    if (_slashTrail.isNotEmpty) {
      for (final pt in _slashTrail) {
        pt.age += dt;
      }
      _slashTrail.removeWhere((pt) => pt.age > 0.22);
      changed = true;
    }

    // Update particles
    if (_particles.isNotEmpty) {
      for (final pt in _particles) {
        pt.age += dt;
        pt.x += pt.vx * dt;
        pt.y += pt.vy * dt;
        pt.vy += 280 * dt;
      }
      _particles.removeWhere((pt) => pt.age >= pt.maxAge);
      changed = true;
    }

    // Update popups
    if (_popups.isNotEmpty) {
      for (final pop in _popups) {
        pop.age += dt;
        pop.y -= 48 * dt;
      }
      _popups.removeWhere((pop) => pop.age >= 0.75);
      changed = true;
    }

    // Decay screen shake
    if (_shakeAmount > 0.1) {
      _shakeAmount *= max(0.0, 1.0 - dt * 12);
      changed = true;
    } else if (_shakeAmount > 0) {
      _shakeAmount = 0;
      changed = true;
    }

    if (_isPlaying && !_isGameOver) {
      _elapsed += dt;
      _spawnCooldown -= dt;

      if (_spawnCooldown <= 0) {
        _spawnWave();
        final difficulty = (_score / 600.0).clamp(0.0, 1.0);
        _spawnCooldown = (0.95 - difficulty * 0.45) + _rng.nextDouble() * 0.28;
      }

      for (int i = _entities.length - 1; i >= 0; i--) {
        final e = _entities[i];
        e.phase += dt * 4.5;
        e.lifeRemaining -= dt;
        e.x += e.vx * dt;
        e.y += e.vy * dt;

        // Soft arena bounce off horizontal walls
        if (e.x < e.radius + 16) {
          e.x = e.radius + 16;
          e.vx = e.vx.abs();
        } else if (e.x > _arenaSize.width - e.radius - 16) {
          e.x = _arenaSize.width - e.radius - 16;
          e.vx = -e.vx.abs();
        }

        if (e.y < e.radius + 80) {
          e.y = e.radius + 80;
          e.vy = e.vy.abs();
        } else if (e.y > _arenaSize.height - e.radius - 30) {
          e.y = _arenaSize.height - e.radius - 30;
          e.vy = -e.vy.abs();
        }

        if (e.lifeRemaining <= 0) {
          if (e.kind == _EntityKind.curse) {
            _combo = 0;
          }
          _entities.removeAt(i);
        }
      }
      changed = true;
    }

    if (changed) setState(() {});
  }

  void _spawnWave() {
    if (_arenaSize.width < 120 || _arenaSize.height < 200) return;

    final difficulty = (_score / 500.0).clamp(0.0, 1.0);
    final count = _rng.nextDouble() < (0.25 + difficulty * 0.35) ? 2 : 1;

    for (int i = 0; i < count; i++) {
      if (_entities.length >= 9) break;
      final isCurse = _rng.nextDouble() > 0.24;
      final radius = isCurse ? 36.0 : 34.0;
      final x = radius +
          24 +
          _rng.nextDouble() * max(20, _arenaSize.width - (radius + 24) * 2);
      final y = radius +
          110 +
          _rng.nextDouble() * max(20, _arenaSize.height - radius * 2 - 170);

      final speed = 45 + difficulty * 85;
      final angle = _rng.nextDouble() * pi * 2;
      final maxLife = max(1.35, 2.7 - difficulty * 1.1);

      _entities.add(
        _ArenaEntity(
          id: _nextId++,
          kind: isCurse ? _EntityKind.curse : _EntityKind.spirit,
          x: x,
          y: y,
          vx: cos(angle) * speed,
          vy: sin(angle) * speed,
          radius: radius,
          maxLife: maxLife,
          seed: _rng.nextDouble(),
        ),
      );
    }
  }

  void _handlePointerDown(Offset pos) {
    if (!_isPlaying || _isGameOver) return;
    _slashedIdsInStroke.clear();
    _slashTrail.add(_SlashPoint(pos));
    _checkHitsAt(pos, isTap: true);
  }

  void _handlePointerMove(Offset pos) {
    if (!_isPlaying || _isGameOver) return;
    _slashTrail.add(_SlashPoint(pos));
    _checkHitsAt(pos, isTap: false);
  }

  void _checkHitsAt(Offset pos, {required bool isTap}) {
    final hitPad = isTap ? 16.0 : 12.0;

    for (int i = _entities.length - 1; i >= 0; i--) {
      final e = _entities[i];
      if (_slashedIdsInStroke.contains(e.id)) continue;

      final dist = (Offset(e.x, e.y) - pos).distance;
      if (dist <= e.radius + hitPad) {
        _slashedIdsInStroke.add(e.id);
        _entities.removeAt(i);

        if (e.kind == _EntityKind.curse) {
          HapticFeedback.lightImpact();
          _combo++;
          final feverMult = _isFever ? 2 : 1;
          final pts = (10 + min<int>(_combo * 2, 30)) * feverMult;
          _score += pts;

          _spawnBurst(
            e.x,
            e.y,
            _isFever ? const Color(0xFFFFB800) : const Color(0xFFFF3366),
            14,
          );
          _popups.add(
            _FloatingText(
              x: e.x,
              y: e.y - 16,
              text: _isFever ? '+$pts FEVER!' : '+$pts',
              color: _isFever
                  ? const Color(0xFFFFB800)
                  : const Color(0xFFFF5E8A),
            ),
          );
        } else {
          // Struck a guardian spirit!
          HapticFeedback.heavyImpact();
          _combo = 0;
          _lives--;
          _shakeAmount = 14.0;
          _spawnBurst(e.x, e.y, const Color(0xFF38BDF8), 16);
          _popups.add(
            _FloatingText(
              x: e.x,
              y: e.y - 16,
              text: 'PROTECTED! -1 ♥',
              color: const Color(0xFFEF4444),
            ),
          );
          if (_lives <= 0) {
            _endGame();
            break;
          }
        }
      }
    }
  }

  void _spawnBurst(double x, double y, Color baseColor, int count) {
    for (int i = 0; i < count; i++) {
      final angle = _rng.nextDouble() * pi * 2;
      final speed = 90 + _rng.nextDouble() * 210;
      _particles.add(
        _Particle(
          x: x,
          y: y,
          vx: cos(angle) * speed,
          vy: sin(angle) * speed - 60,
          size: 3 + _rng.nextDouble() * 4,
          color: baseColor,
          maxAge: 0.35 + _rng.nextDouble() * 0.25,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final shakeX = _shakeAmount > 0
        ? (_rng.nextDouble() * 2 - 1) * _shakeAmount
        : 0.0;
    final shakeY = _shakeAmount > 0
        ? (_rng.nextDouble() * 2 - 1) * _shakeAmount
        : 0.0;

    return Scaffold(
      backgroundColor: const Color(0xFF07080F),
      body: LayoutBuilder(
        builder: (context, constraints) {
          _arenaSize = constraints.biggest;
          return Transform.translate(
            offset: Offset(shakeX, shakeY),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 60fps Arena Canvas
                Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) => _handlePointerDown(e.localPosition),
                  onPointerMove: (e) => _handlePointerMove(e.localPosition),
                  child: CustomPaint(
                    painter: _CursePurgePainter(
                      entities: _entities,
                      slashTrail: _slashTrail,
                      particles: _particles,
                      popups: _popups,
                      isFever: _isFever,
                      elapsed: _elapsed,
                    ),
                  ),
                ),

                // Top HUD
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 18, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            IconButton(
                              onPressed: () => Navigator.pop(context),
                              icon: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.arrow_back_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$_score',
                                  style: AppTheme.displayFont(
                                    color: Colors.white,
                                    fontSize: 30,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                if (_combo > 1)
                                  Text(
                                    _isFever
                                        ? 'DOMAIN FEVER · ${_combo}x'
                                        : '${_combo}x COMBO',
                                    style: AppTheme.bodyFont(
                                      color: _isFever
                                          ? const Color(0xFFFFB800)
                                          : const Color(0xFFFF3366),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                              ],
                            ),
                            const Spacer(),
                            Row(
                              children: List.generate(3, (i) {
                                final alive = i < _lives;
                                return Padding(
                                  padding: const EdgeInsets.only(left: 5),
                                  child: Icon(
                                    alive
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    color: alive
                                        ? const Color(0xFFFF3366)
                                        : Colors.white24,
                                    size: 26,
                                  ),
                                );
                              }),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // Start / Game Over Overlay
                if (!_isPlaying)
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 380),
                        padding: const EdgeInsets.all(26),
                        decoration: BoxDecoration(
                          color: const Color(0xE6121420),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _isGameOver ? 'PURGE ENDED' : 'CURSE PURGE',
                              style: AppTheme.editorialFont(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 2,
                              ),
                            ),
                            const SizedBox(height: 10),
                            if (_isGameOver) ...[
                              Text(
                                '$_score XP',
                                style: AppTheme.displayFont(
                                  color: const Color(0xFFFF3366),
                                  fontSize: 34,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Best Score: $_highScore',
                                style: AppTheme.bodyFont(
                                  color: const Color(0xFFFFB800),
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ] else ...[
                              Text(
                                'Swipe across curses to slice them with your katana. Avoid hitting blue shrine spirits!',
                                textAlign: TextAlign.center,
                                style: AppTheme.bodyFont(
                                  color: Colors.white70,
                                  fontSize: 13.5,
                                  height: 1.5,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 18,
                                runSpacing: 8,
                                children: [
                                  _legendDot(
                                    const Color(0xFFE11D48),
                                    'Slash Curses',
                                  ),
                                  _legendDot(
                                    const Color(0xFF38BDF8),
                                    'Spare Spirits',
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 24),
                            SizedBox(
                              width: double.infinity,
                              height: 52,
                              child: ElevatedButton(
                                onPressed: _startGame,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFE11D48),
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                child: Text(
                                  _isGameOver ? 'Play Again' : 'Start Purge',
                                  style: AppTheme.bodyFont(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ).animate().scale(
                            begin: const Offset(0.92, 0.92),
                            duration: 240.ms,
                            curve: Curves.easeOutBack,
                          ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _legendDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: AppTheme.bodyFont(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _CursePurgePainter extends CustomPainter {
  final List<_ArenaEntity> entities;
  final List<_SlashPoint> slashTrail;
  final List<_Particle> particles;
  final List<_FloatingText> popups;
  final bool isFever;
  final double elapsed;

  _CursePurgePainter({
    required this.entities,
    required this.slashTrail,
    required this.particles,
    required this.popups,
    required this.isFever,
    required this.elapsed,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Clean solid nocturnal backdrop (no purple, no gradients)
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = isFever ? const Color(0xFF140B0F) : const Color(0xFF0B0C10),
    );

    // Subtle solid crimson moon
    final moonCenter = Offset(size.width * 0.78, size.height * 0.22);
    canvas.drawCircle(
      moonCenter,
      62,
      Paint()
        ..color = (isFever
                ? const Color(0xFFF59E0B)
                : const Color(0xFFE11D48))
            .withValues(alpha: 0.12),
    );
    canvas.drawCircle(
      moonCenter,
      34,
      Paint()
        ..color = (isFever
                ? const Color(0xFFF59E0B)
                : const Color(0xFFE11D48))
            .withValues(alpha: 0.28),
    );

    // Subtle grid aura lines
    final gridPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.03)
      ..strokeWidth = 1;
    for (double y = 80; y < size.height; y += 64) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    // Draw entities
    for (final e in entities) {
      final center = Offset(e.x, e.y + sin(e.phase) * 4);
      final lifeRatio = (e.lifeRemaining / e.maxLife).clamp(0.0, 1.0);

      // Fuse countdown ring
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: e.radius + 7),
        -pi / 2,
        2 * pi * lifeRatio,
        false,
        Paint()
          ..color = (e.kind == _EntityKind.curse
                  ? const Color(0xFFE11D48)
                  : const Color(0xFF38BDF8))
              .withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8
          ..strokeCap = StrokeCap.round,
      );

      if (e.kind == _EntityKind.curse) {
        _drawCurse(canvas, center, e.radius);
      } else {
        _drawSpirit(canvas, center, e.radius);
      }
    }

    // Draw particles
    for (final pt in particles) {
      final alpha = (1.0 - pt.age / pt.maxAge).clamp(0.0, 1.0);
      canvas.drawCircle(
        Offset(pt.x, pt.y),
        pt.size * alpha,
        Paint()..color = pt.color.withValues(alpha: alpha),
      );
    }

    // Draw katana slash ribbon trail
    if (slashTrail.length > 1) {
      for (int i = 1; i < slashTrail.length; i++) {
        final a = slashTrail[i - 1];
        final b = slashTrail[i];
        if ((a.pos - b.pos).distance > 140) continue;
        final t = (1.0 - b.age / 0.22).clamp(0.0, 1.0);
        if (t <= 0) continue;

        final glow = Paint()
          ..color = (isFever
                  ? const Color(0xFFFFB800)
                  : const Color(0xFFFF3366))
              .withValues(alpha: t * 0.65)
          ..strokeWidth = 14 * t
          ..strokeCap = StrokeCap.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
        canvas.drawLine(a.pos, b.pos, glow);

        final core = Paint()
          ..color = Colors.white.withValues(alpha: t)
          ..strokeWidth = 4.5 * t
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(a.pos, b.pos, core);
      }
    }

    // Draw floating score popups
    for (final pop in popups) {
      final alpha = (1.0 - pop.age / 0.75).clamp(0.0, 1.0);
      final tp = TextPainter(
        text: TextSpan(
          text: pop.text,
          style: TextStyle(
            color: pop.color.withValues(alpha: alpha),
            fontSize: 15,
            fontWeight: FontWeight.w900,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(pop.x - tp.width / 2, pop.y));
    }
  }

  void _drawCurse(Canvas canvas, Offset c, double r) {
    final maskPath = Path()
      ..moveTo(c.dx, c.dy - r * 0.85)
      ..lineTo(c.dx + r * 0.78, c.dy - r * 0.1)
      ..lineTo(c.dx + r * 0.52, c.dy + r * 0.76)
      ..lineTo(c.dx, c.dy + r * 0.92)
      ..lineTo(c.dx - r * 0.52, c.dy + r * 0.76)
      ..lineTo(c.dx - r * 0.78, c.dy - r * 0.1)
      ..close();

    canvas.drawPath(maskPath, Paint()..color = const Color(0xFF1A1C24));
    canvas.drawPath(
      maskPath,
      Paint()
        ..color = const Color(0xFFE11D48)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );

    // Glowing eyes
    final eyePaint = Paint()..color = const Color(0xFFE11D48);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(c.dx - r * 0.28, c.dy - r * 0.08),
        width: r * 0.34,
        height: r * 0.14,
      ),
      eyePaint,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(c.dx + r * 0.28, c.dy - r * 0.08),
        width: r * 0.34,
        height: r * 0.14,
      ),
      eyePaint,
    );
  }

  void _drawSpirit(Canvas canvas, Offset c, double r) {
    // Halo + shrine spirit emblem
    canvas.drawCircle(c, r * 0.74, Paint()..color = const Color(0xFFE0F2FE));
    canvas.drawCircle(
      c,
      r * 0.74,
      Paint()
        ..color = const Color(0xFF38BDF8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );

    // Friendly curved eyes + blush
    final eyePaint = Paint()
      ..color = const Color(0xFF0F172A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(c.dx - r * 0.24, c.dy),
        width: r * 0.24,
        height: r * 0.18,
      ),
      pi,
      pi,
      false,
      eyePaint,
    );
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(c.dx + r * 0.24, c.dy),
        width: r * 0.24,
        height: r * 0.18,
      ),
      pi,
      pi,
      false,
      eyePaint,
    );

    final blush = Paint()..color = const Color(0xFF38BDF8).withValues(alpha: 0.45);
    canvas.drawCircle(Offset(c.dx - r * 0.34, c.dy + r * 0.18), r * 0.1, blush);
    canvas.drawCircle(Offset(c.dx + r * 0.34, c.dy + r * 0.18), r * 0.1, blush);
  }

  @override
  bool shouldRepaint(covariant _CursePurgePainter oldDelegate) => true;
}
