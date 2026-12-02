import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ArcadeStats {
  final int quizHigh;
  final int scrambleHigh;
  final int genreHigh;
  final int purgeHigh;
  final int totalXp;
  final int gamesPlayed;

  const ArcadeStats({
    required this.quizHigh,
    required this.scrambleHigh,
    required this.genreHigh,
    required this.purgeHigh,
    required this.totalXp,
    required this.gamesPlayed,
  });

  int get combinedBest => quizHigh + scrambleHigh + genreHigh + purgeHigh;

  String get rankTitle {
    if (totalXp >= 3000) return 'Sovereign';
    if (totalXp >= 1500) return 'Hashira';
    if (totalXp >= 750) return 'Jounin';
    if (totalXp >= 300) return 'Chunin';
    if (totalXp >= 100) return 'Genin';
    return 'Initiate';
  }
}

class ArcadeStatsService {
  static const String kQuizKey = 'quiz_high_score';
  static const String kScrambleKey = 'scramble_high_score';
  static const String kGenreKey = 'genre_high_score';
  static const String kPurgeKey = 'demon_purge_high_score';
  static const String kTotalXpKey = 'arcade_total_xp';
  static const String kGamesPlayedKey = 'arcade_games_played';

  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static Future<ArcadeStats> load() async {
    final prefs = await SharedPreferences.getInstance();
    return ArcadeStats(
      quizHigh: prefs.getInt(kQuizKey) ?? 0,
      scrambleHigh: prefs.getInt(kScrambleKey) ?? 0,
      genreHigh: prefs.getInt(kGenreKey) ?? 0,
      purgeHigh: prefs.getInt(kPurgeKey) ?? 0,
      totalXp: prefs.getInt(kTotalXpKey) ?? 0,
      gamesPlayed: prefs.getInt(kGamesPlayedKey) ?? 0,
    );
  }

  static Future<int> recordRun({
    required String highScoreKey,
    required int score,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final currentBest = prefs.getInt(highScoreKey) ?? 0;
    final best = score > currentBest ? score : currentBest;
    if (score > currentBest) {
      await prefs.setInt(highScoreKey, score);
    }
    final xp = prefs.getInt(kTotalXpKey) ?? 0;
    final played = prefs.getInt(kGamesPlayedKey) ?? 0;
    await prefs.setInt(kTotalXpKey, xp + score);
    await prefs.setInt(kGamesPlayedKey, played + 1);
    revision.value++;
    return best;
  }
}
