import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class RecommendationService {
  static const String _anilistUrl = 'https://graphql.anilist.co';
  static const String _jikanUrl = 'https://api.jikan.moe/v4';

  static Future<List<Map<String, dynamic>>> getRecommendations(
    List<Map<String, dynamic>> userAnimeList,
  ) async {
    final profile = _buildUserProfile(userAnimeList);
    if (profile.isEmpty) {
      return _getTrendingAniList(userAnimeList);
    }

    final topGenres = profile.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    if (topGenres.isEmpty) {
      return _getTrendingAniList(userAnimeList);
    }

    final genreNames = topGenres.take(2).map((e) => e.key).toList();
    final matchedNames = genreNames.join(' & ');

    // 1. Try AniList GraphQL first
    try {
      const gql = '''
        query (\$genres: [String]) {
          Page(page: 1, perPage: 30) {
            media(type: ANIME, isAdult: false, genre_in: \$genres, sort: SCORE_DESC) {
              id
              idMal
              title { english romaji }
              coverImage { extraLarge large }
              averageScore
              episodes
              format
              genres
              description(asHtml: false)
            }
          }
        }
      ''';
      final res = await http
          .post(
            Uri.parse(_anilistUrl),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'query': gql,
              'variables': {'genres': genreNames},
            }),
          )
          .timeout(const Duration(seconds: 9));

      if (res.statusCode == 200) {
        final media = jsonDecode(res.body)['data']?['Page']?['media'] as List?;
        if (media != null && media.isNotEmpty) {
          final seen = userAnimeList
              .map((e) => _normalizeTitle(e['title'].toString()))
              .toSet();
          final sessionRoots = <String>{};
          final results = <Map<String, dynamic>>[];

          for (final item in media) {
            final t = item['title'] as Map<String, dynamic>? ?? {};
            final title = (t['english'] != null &&
                    t['english'].toString().trim().isNotEmpty)
                ? t['english'].toString()
                : (t['romaji']?.toString() ?? '');
            if (title.isEmpty) continue;

            final root = _normalizeTitle(title);
            if (seen.contains(root) || sessionRoots.contains(root)) continue;
            sessionRoots.add(root);

            final num? rawScore = item['averageScore'] as num?;
            final score = rawScore != null ? rawScore.toDouble() / 10.0 : 0.0;
            final genresList = (item['genres'] as List? ?? [])
                .map((g) => {'name': g.toString()})
                .toList();

            results.add({
              'title': title,
              'poster_url': item['coverImage']?['extraLarge'] ??
                  item['coverImage']?['large'] ??
                  '',
              'mal_id': item['idMal'] ?? item['id'],
              'anilist_id': item['id'],
              'type': item['format'] == 'MOVIE' ? 'Movie' : 'TV',
              'genre': genresList.isNotEmpty
                  ? genresList.first['name']
                  : genreNames.first,
              'genres': genresList,
              'seed_title': matchedNames,
              'score': score,
              'rating': score,
              'episodes': item['episodes'],
              'synopsis': (item['description'] ?? '')
                  .toString()
                  .replaceAll(RegExp(r'<[^>]+>'), '')
                  .trim(),
            });

            if (results.length >= 12) break;
          }

          if (results.isNotEmpty) return results;
        }
      }
    } catch (e) {
      debugPrint('RecommendationService AniList error: $e');
    }

    // 2. Fallback to Jikan
    final genreIds = topGenres
        .take(2)
        .map((e) => _genreMap[e.key])
        .whereType<int>()
        .join(',');

    try {
      final response = await http
          .get(
            Uri.parse(
              '$_jikanUrl/anime?genres=$genreIds&order_by=score&sort=desc&sfw=true&limit=25',
            ),
          )
          .timeout(const Duration(seconds: 7));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body)['data'] as List? ?? [];
        final userSeenRoots = userAnimeList
            .map((e) => _normalizeTitle(e['title'].toString()))
            .toSet();
        final List<Map<String, dynamic>> recommendations = [];
        final Set<String> currentSessionRoots = {};

        for (final item in data) {
          final title = item['title_english'] ?? item['title'];
          if (title == null) continue;
          final rootTitle = _normalizeTitle(title.toString());
          if (userSeenRoots.contains(rootTitle) ||
              currentSessionRoots.contains(rootTitle)) {
            continue;
          }
          final num? rawScore = item['score'] as num?;
          final score = rawScore?.toDouble() ?? 0.0;
          if (score > 0 && score < 6.5) continue;
          currentSessionRoots.add(rootTitle);

          final genresList = (item['genres'] as List?)
                  ?.map((g) => g['name'].toString())
                  .toList() ??
              [];

          recommendations.add({
            'title': title,
            'poster_url': item['images']?['jpg']?['large_image_url'] ?? '',
            'mal_id': item['mal_id'],
            'type': item['type'] ?? 'TV',
            'genre':
                genresList.isNotEmpty ? genresList.first : topGenres.first.key,
            'genres': item['genres'],
            'seed_title': matchedNames,
            'score': score,
            'rating': score,
            'episodes': item['episodes'],
            'synopsis': (item['synopsis'] ?? '')
                .toString()
                .replaceAll('[Written by MAL Rewrite]', '')
                .trim(),
          });

          if (recommendations.length >= 12) break;
        }
        if (recommendations.isNotEmpty) return recommendations;
      }
    } catch (_) {}

    return _getTrendingAniList(userAnimeList);
  }

  static Future<List<Map<String, dynamic>>> _getTrendingAniList(
    List<Map<String, dynamic>> userAnimeList,
  ) async {
    try {
      const gql = '''
        query {
          Page(page: 1, perPage: 25) {
            media(type: ANIME, isAdult: false, sort: TRENDING_DESC) {
              id
              idMal
              title { english romaji }
              coverImage { extraLarge large }
              averageScore
              episodes
              format
              genres
              description(asHtml: false)
            }
          }
        }
      ''';
      final res = await http
          .post(
            Uri.parse(_anilistUrl),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({'query': gql}),
          )
          .timeout(const Duration(seconds: 8));
      if (res.statusCode == 200) {
        final media = jsonDecode(res.body)['data']?['Page']?['media'] as List? ?? [];
        final seen = userAnimeList
            .map((e) => _normalizeTitle(e['title'].toString()))
            .toSet();
        final session = <String>{};
        final list = <Map<String, dynamic>>[];

        for (final item in media) {
          final t = item['title'] as Map<String, dynamic>? ?? {};
          final title = (t['english'] != null &&
                  t['english'].toString().trim().isNotEmpty)
              ? t['english'].toString()
              : (t['romaji']?.toString() ?? '');
          if (title.isEmpty) continue;
          final root = _normalizeTitle(title);
          if (seen.contains(root) || session.contains(root)) continue;
          session.add(root);
          final num? rawScore = item['averageScore'] as num?;
          final score = rawScore != null ? rawScore.toDouble() / 10.0 : 0.0;
          final genresList = (item['genres'] as List? ?? [])
              .map((g) => {'name': g.toString()})
              .toList();

          list.add({
            'title': title,
            'poster_url': item['coverImage']?['extraLarge'] ??
                item['coverImage']?['large'] ??
                '',
            'mal_id': item['idMal'] ?? item['id'],
            'anilist_id': item['id'],
            'type': item['format'] == 'MOVIE' ? 'Movie' : 'TV',
            'genre': genresList.isNotEmpty ? genresList.first['name'] : 'Trending',
            'genres': genresList,
            'seed_title': 'Trending Now',
            'score': score,
            'rating': score,
            'episodes': item['episodes'],
            'synopsis': (item['description'] ?? '')
                .toString()
                .replaceAll(RegExp(r'<[^>]+>'), '')
                .trim(),
          });
          if (list.length >= 12) break;
        }
        return list;
      }
    } catch (_) {}
    return [];
  }

  static String _normalizeTitle(String title) {
    String root = title.toLowerCase();
    root = root.replaceAll(
      RegExp(r'\s+(:?season|part|cour)\s+\d+.*$', caseSensitive: false),
      '',
    );
    root = root.replaceAll(
      RegExp(r'\s+\d+(?:st|nd|rd|th)\s+season.*$', caseSensitive: false),
      '',
    );
    root = root.replaceAll(
      RegExp(r':\s+the\s+final\s+season.*$', caseSensitive: false),
      '',
    );
    root = root.replaceAll(RegExp(r'[:\-]'), '');
    return root.trim();
  }

  static Map<String, double> _buildUserProfile(
    List<Map<String, dynamic>> animeList,
  ) {
    final Map<String, double> genreScores = {};

    for (final anime in animeList) {
      final status = anime['status'];
      if (status == 'Dropped') continue;

      final genreRaw = anime['genre'];
      if (genreRaw == null || genreRaw == 'Unknown') continue;

      final genres = genreRaw.toString().split(RegExp(r'[,/]'));

      double weight = 1.0;
      if (status == 'Completed') weight += 2.5;
      if (status == 'Watching') weight += 1.5;
      if (status == 'Waiting') weight += 1.5;

      final rating = (anime['rating'] as num?)?.toDouble() ?? 0;
      weight += rating * 0.8;

      for (final g in genres) {
        final cleanGenre = g.trim();
        if (_genreMap.containsKey(cleanGenre)) {
          genreScores[cleanGenre] = (genreScores[cleanGenre] ?? 0) + weight;
        }
      }
    }
    return genreScores;
  }

  static const Map<String, int> _genreMap = {
    'Action': 1,
    'Adventure': 2,
    'Cars': 3,
    'Comedy': 4,
    'Avant Garde': 5,
    'Avante Garde': 5,
    'Demons': 6,
    'Mystery': 7,
    'Drama': 8,
    'Ecchi': 9,
    'Fantasy': 10,
    'Game': 11,
    'Hentai': 12,
    'Historical': 13,
    'Horror': 14,
    'Kids': 15,
    'Magic': 16,
    'Martial Arts': 17,
    'Mecha': 18,
    'Music': 19,
    'Parody': 20,
    'Samurai': 21,
    'Romance': 22,
    'School': 23,
    'Sci-Fi': 24,
    'Shoujo': 25,
    'Shoujo Ai': 26,
    'Shounen': 27,
    'Shounen Ai': 28,
    'Space': 29,
    'Sports': 30,
    'Super Power': 31,
    'Vampire': 32,
    'Yaoi': 33,
    'Yuri': 34,
    'Harem': 35,
    'Slice of Life': 36,
    'Supernatural': 37,
    'Military': 38,
    'Police': 39,
    'Psychological': 40,
    'Thriller': 41,
    'Seinen': 42,
    'Josei': 43,
  };
}
