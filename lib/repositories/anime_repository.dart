import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AnimeRepository {
  AnimeRepository._internal();
  static final AnimeRepository instance = AnimeRepository._internal();
  factory AnimeRepository() => instance;

  static const String _anilistUrl = 'https://graphql.anilist.co';
  static const String _jikanUrl = 'https://api.jikan.moe/v4';

  final Map<String, List<Map<String, dynamic>>> _listMemCache = {};
  final Map<String, Map<String, dynamic>> _detailsMemCache = {};
  final Map<String, List<Map<String, dynamic>>> _charsMemCache = {};
  final Map<String, List<Map<String, dynamic>>> _recsMemCache = {};

  static const String _mediaFields = '''
    id
    idMal
    title { english romaji }
    coverImage { extraLarge large }
    averageScore
    episodes
    duration
    format
    status
    season
    seasonYear
    source
    genres
    description(asHtml: false)
    studios(isMain: true) { nodes { name } }
    nextAiringEpisode { episode airingAt }
    rankings { rank type allTime }
  ''';

  Future<Map<String, dynamic>?> _postAniList(
    String query,
    Map<String, dynamic> variables,
  ) async {
    try {
      final res = await http
          .post(
            Uri.parse(_anilistUrl),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({'query': query, 'variables': variables}),
          )
          .timeout(const Duration(seconds: 9));
      if (res.statusCode == 200) {
        final decoded = jsonDecode(res.body) as Map<String, dynamic>;
        return decoded['data'] as Map<String, dynamic>?;
      }
    } catch (_) {}
    return null;
  }

  Map<String, dynamic> _mapAniListMedia(Map<String, dynamic> m) {
    final titles = m['title'] as Map<String, dynamic>? ?? {};
    final eng = titles['english']?.toString();
    final romaji = titles['romaji']?.toString();
    final displayTitle = (eng != null && eng.trim().isNotEmpty)
        ? eng
        : (romaji ?? 'Unknown');

    final cover = m['coverImage'] as Map<String, dynamic>? ?? {};
    final imageUrl =
        (cover['extraLarge'] ?? cover['large'] ?? '').toString();

    final rawScore = m['averageScore'] as num?;
    final score = rawScore != null ? (rawScore.toDouble() / 10.0) : null;

    final rawGenres = m['genres'] as List? ?? [];
    final mappedGenres =
        rawGenres.map((g) => {'name': g.toString()}).toList();

    final studioNodes = m['studios']?['nodes'] as List? ?? [];
    final mappedStudios = studioNodes
        .map((s) => {'name': (s['name'] ?? '').toString()})
        .where((s) => (s['name'] as String).isNotEmpty)
        .toList();

    final rawDesc = (m['description'] ?? '').toString();
    final cleanDesc = rawDesc
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .trim();

    final formatRaw = (m['format'] ?? 'TV').toString();
    final typeLabel = formatRaw == 'MOVIE'
        ? 'Movie'
        : formatRaw == 'TV_SHORT'
            ? 'TV'
            : formatRaw;

    final statusRaw = (m['status'] ?? '').toString();
    final statusLabel = statusRaw == 'RELEASING'
        ? 'Currently Airing'
        : statusRaw == 'NOT_YET_RELEASED'
            ? 'Not yet aired'
            : 'Finished Airing';

    final rankings = m['rankings'] as List? ?? [];
    dynamic topRank;
    for (final r in rankings) {
      if (r is Map && r['allTime'] == true && r['type'] == 'RATED') {
        topRank = r['rank'];
        break;
      }
    }
    topRank ??= rankings.isNotEmpty ? rankings.first['rank'] : null;

    final durationMins = m['duration'];
    final durationText =
        durationMins != null ? '$durationMins min per ep' : null;

    final seasonRaw = m['season']?.toString();
    final seasonLower = seasonRaw?.toLowerCase();

    return {
      'mal_id': m['idMal'] ?? m['id'],
      'anilist_id': m['id'],
      'title': romaji ?? displayTitle,
      'title_english': displayTitle,
      'poster_url': imageUrl,
      'images': {
        'jpg': {
          'large_image_url': imageUrl,
          'image_url': imageUrl,
        },
      },
      'score': score,
      'episodes': m['episodes'],
      'type': typeLabel,
      'status': statusLabel,
      'genres': mappedGenres,
      'genre': mappedGenres.isNotEmpty ? mappedGenres.first['name'] : 'Anime',
      'studios': mappedStudios,
      'synopsis': cleanDesc,
      'season': seasonLower,
      'year': m['seasonYear'],
      'duration': durationText,
      'source': _formatSource(m['source']?.toString()),
      'rank': topRank,
    };
  }

  String? _formatSource(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    return raw
        .toLowerCase()
        .split('_')
        .map((w) => w.isEmpty ? '' : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
  }

  String _currentAnimeSeason() {
    final month = DateTime.now().month;
    if (month <= 3) return 'WINTER';
    if (month <= 6) return 'SPRING';
    if (month <= 9) return 'SUMMER';
    return 'FALL';
  }

  Future<List<Map<String, dynamic>>> getTrendingAnime({
    bool forceRefresh = false,
  }) {
    return _fetchListWithCache(
      cacheKey: 'home_trending_v4',
      legacyKeys: const ['home_trending_v3'],
      forceRefresh: forceRefresh,
      aniListLoader: () => _queryAniListPage(
        'sort: TRENDING_DESC, status: RELEASING',
        15,
      ),
      jikanFallbackUrl: '$_jikanUrl/top/anime?filter=airing&sfw=true&limit=15',
    );
  }

  Future<List<Map<String, dynamic>>> getSeasonalAnime({
    bool forceRefresh = false,
  }) {
    final season = _currentAnimeSeason();
    final year = DateTime.now().year;
    return _fetchListWithCache(
      cacheKey: 'home_seasonal_v4',
      legacyKeys: const ['home_seasonal_v3'],
      forceRefresh: forceRefresh,
      aniListLoader: () => _queryAniListPage(
        'season: $season, seasonYear: $year, sort: POPULARITY_DESC',
        15,
      ),
      jikanFallbackUrl: '$_jikanUrl/seasons/now?sfw=true&limit=15',
    );
  }

  Future<List<Map<String, dynamic>>> getUpcomingAnime({
    bool forceRefresh = false,
  }) {
    return _fetchListWithCache(
      cacheKey: 'home_upcoming_v4',
      legacyKeys: const ['home_upcoming_v3'],
      forceRefresh: forceRefresh,
      aniListLoader: () => _queryAniListPage(
        'status: NOT_YET_RELEASED, sort: POPULARITY_DESC',
        15,
      ),
      jikanFallbackUrl: '$_jikanUrl/seasons/upcoming?sfw=true&limit=15',
    );
  }

  Future<List<Map<String, dynamic>>> getTopRatedAnime({
    bool forceRefresh = false,
  }) {
    return _fetchListWithCache(
      cacheKey: 'home_toprated_v4',
      legacyKeys: const ['home_toprated_v3'],
      forceRefresh: forceRefresh,
      aniListLoader: () => _queryAniListPage(
        'sort: SCORE_DESC',
        15,
      ),
      jikanFallbackUrl: '$_jikanUrl/top/anime?sfw=true&limit=15',
    );
  }

  Future<List<Map<String, dynamic>>> getAnimeByGenre(
    int genreId, {
    String? genreName,
    bool forceRefresh = false,
  }) {
    final resolvedName = genreName ?? _genreIdToName[genreId] ?? 'Action';
    return _fetchListWithCache(
      cacheKey: 'genre_${genreId}_v4',
      legacyKeys: ['genre_${genreId}_v3'],
      forceRefresh: forceRefresh,
      aniListLoader: () async {
        const query = '''
          query (\$genre: String, \$perPage: Int) {
            Page(page: 1, perPage: \$perPage) {
              media(type: ANIME, isAdult: false, genre: \$genre, sort: SCORE_DESC) {
                $_mediaFields
              }
            }
          }
        ''';
        final data = await _postAniList(query, {
          'genre': resolvedName,
          'perPage': 20,
        });
        final media = data?['Page']?['media'] as List? ?? [];
        return media
            .map((m) => _mapAniListMedia(Map<String, dynamic>.from(m as Map)))
            .toList();
      },
      jikanFallbackUrl:
          '$_jikanUrl/anime?genres=$genreId&order_by=score&sort=desc&sfw=true&limit=20',
    );
  }

  Future<List<Map<String, dynamic>>> _queryAniListPage(
    String filterClause,
    int limit,
  ) async {
    final query = '''
      query {
        Page(page: 1, perPage: $limit) {
          media(type: ANIME, isAdult: false, $filterClause) {
            $_mediaFields
          }
        }
      }
    ''';
    final data = await _postAniList(query, const {});
    final media = data?['Page']?['media'] as List? ?? [];
    return media
        .map((m) => _mapAniListMedia(Map<String, dynamic>.from(m as Map)))
        .toList();
  }

  Future<List<Map<String, dynamic>>> searchAnime(
    String queryText, {
    String? type,
    int limit = 24,
  }) async {
    final trimmed = queryText.trim();
    if (trimmed.isEmpty) return [];

    // 1. Try AniList GraphQL search first (fast & high-res)
    final formatFilter = _mapSearchFormat(type);
    final String gql = formatFilter != null
        ? '''
      query (\$search: String, \$format: MediaFormat, \$perPage: Int) {
        Page(page: 1, perPage: \$perPage) {
          media(type: ANIME, isAdult: false, search: \$search, format: \$format, sort: SEARCH_MATCH) {
            $_mediaFields
          }
        }
      }
    '''
        : '''
      query (\$search: String, \$perPage: Int) {
        Page(page: 1, perPage: \$perPage) {
          media(type: ANIME, isAdult: false, search: \$search, sort: SEARCH_MATCH) {
            $_mediaFields
          }
        }
      }
    ''';

    final vars = <String, dynamic>{
      'search': trimmed,
      'perPage': limit,
    };
    if (formatFilter != null) vars['format'] = formatFilter;

    final aniData = await _postAniList(gql, vars);
    final aniMedia = aniData?['Page']?['media'] as List?;
    if (aniMedia != null && aniMedia.isNotEmpty) {
      return aniMedia
          .map((m) => _mapAniListMedia(Map<String, dynamic>.from(m as Map)))
          .toList();
    }

    // 2. Fallback to Jikan
    try {
      final encoded = Uri.encodeQueryComponent(trimmed);
      final typeQuery = (type != null && type != 'All')
          ? '&type=${Uri.encodeQueryComponent(type.toLowerCase())}'
          : '';
      final response = await http
          .get(
            Uri.parse(
              '$_jikanUrl/anime?q=$encoded$typeQuery&sfw=true&order_by=members&sort=desc&limit=$limit',
            ),
          )
          .timeout(const Duration(seconds: 7));
      if (response.statusCode == 200) {
        final raw = jsonDecode(response.body)['data'] as List? ?? [];
        return raw.map((e) => Map<String, dynamic>.from(e as Map)).toList();
      }
    } catch (_) {}

    return [];
  }

  String? _mapSearchFormat(String? type) {
    if (type == null || type == 'All') return null;
    switch (type.toUpperCase()) {
      case 'TV':
        return 'TV';
      case 'MOVIE':
        return 'MOVIE';
      case 'OVA':
        return 'OVA';
      case 'SPECIAL':
        return 'SPECIAL';
      default:
        return null;
    }
  }

  Future<Map<String, dynamic>?> getAnimeDetails({
    int? malId,
    int? anilistId,
    String? title,
  }) async {
    final cacheKey = 'd_${anilistId ?? malId ?? title}';
    if (_detailsMemCache.containsKey(cacheKey)) {
      return _detailsMemCache[cacheKey];
    }

    const richQuery = '''
      query (\$id: Int, \$idMal: Int, \$search: String) {
        Media(type: ANIME, id: \$id, idMal: \$idMal, search: \$search) {
          $_mediaFields
          characters(sort: ROLE, perPage: 12) {
            edges {
              role
              node {
                name { full }
                image { large }
              }
            }
          }
          recommendations(sort: RATING_DESC, perPage: 10) {
            nodes {
              mediaRecommendation {
                $_mediaFields
              }
            }
          }
        }
      }
    ''';

    final vars = <String, dynamic>{};
    if (anilistId != null) {
      vars['id'] = anilistId;
    } else if (malId != null) {
      vars['idMal'] = malId;
    } else if (title != null && title.trim().isNotEmpty) {
      vars['search'] = title.trim();
    } else {
      return null;
    }

    var data = await _postAniList(richQuery, vars);
    var media = data?['Media'] as Map<String, dynamic>?;

    // If malId lookup missed, fallback to title search
    if (media == null && title != null && title.trim().isNotEmpty) {
      data = await _postAniList(richQuery, {'search': title.trim()});
      media = data?['Media'] as Map<String, dynamic>?;
    }

    if (media != null) {
      final mapped = _mapAniListMedia(media);

      // Parse characters into Jikan-compatible structure
      final charEdges = media['characters']?['edges'] as List? ?? [];
      final chars = charEdges.map((edge) {
        final node = edge['node'] as Map<String, dynamic>? ?? {};
        final img = node['image']?['large']?.toString() ?? '';
        return {
          'role': _formatSource(edge['role']?.toString()) ?? 'Main',
          'character': {
            'name': node['name']?['full']?.toString() ?? '',
            'images': {
              'jpg': {'image_url': img},
            },
          },
        };
      }).toList();

      // Parse recommendations
      final recNodes = media['recommendations']?['nodes'] as List? ?? [];
      final recs = <Map<String, dynamic>>[];
      for (final node in recNodes) {
        final recMedia = node['mediaRecommendation'] as Map<String, dynamic>?;
        if (recMedia != null) {
          final m = _mapAniListMedia(recMedia);
          recs.add({'entry': m});
        }
      }

      _charsMemCache[cacheKey] = chars;
      _recsMemCache[cacheKey] = recs;
      mapped['_embedded_characters'] = chars;
      mapped['_embedded_recommendations'] = recs;
      _detailsMemCache[cacheKey] = mapped;
      return mapped;
    }

    // Jikan fallback
    if (malId != null) {
      try {
        final res = await http
            .get(Uri.parse('$_jikanUrl/anime/$malId/full'))
            .timeout(const Duration(seconds: 7));
        if (res.statusCode == 200) {
          final d = Map<String, dynamic>.from(jsonDecode(res.body)['data'] as Map);
          _detailsMemCache[cacheKey] = d;
          return d;
        }
      } catch (_) {}
    }

    return null;
  }

  Future<List<Map<String, dynamic>>> getAnimeCharacters(
    int id, {
    String? title,
  }) async {
    final key = 'd_$id';
    if (_charsMemCache.containsKey(key)) return _charsMemCache[key]!;
    if (title != null) {
      final byTitle = _charsMemCache['d_$title'];
      if (byTitle != null) return byTitle;
    }
    try {
      final res = await http
          .get(Uri.parse('$_jikanUrl/anime/$id/characters'))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final raw = jsonDecode(res.body)['data'] as List? ?? [];
        final parsed =
            raw.take(12).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _charsMemCache[key] = parsed;
        return parsed;
      }
    } catch (_) {}
    return [];
  }

  Future<List<Map<String, dynamic>>> getAnimeRecommendations(
    int id, {
    String? title,
  }) async {
    final key = 'd_$id';
    if (_recsMemCache.containsKey(key)) return _recsMemCache[key]!;
    if (title != null) {
      final byTitle = _recsMemCache['d_$title'];
      if (byTitle != null) return byTitle;
    }
    try {
      final res = await http
          .get(Uri.parse('$_jikanUrl/anime/$id/recommendations'))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        final raw = jsonDecode(res.body)['data'] as List? ?? [];
        final parsed =
            raw.take(10).map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _recsMemCache[key] = parsed;
        return parsed;
      }
    } catch (_) {}
    return [];
  }

  Future<List<Map<String, dynamic>>> _fetchListWithCache({
    required String cacheKey,
    required List<String> legacyKeys,
    required Future<List<Map<String, dynamic>>> Function() aniListLoader,
    required String jikanFallbackUrl,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _listMemCache.containsKey(cacheKey)) {
      return _listMemCache[cacheKey]!;
    }

    final prefs = await SharedPreferences.getInstance();
    final diskCached = await _readFromDisk(prefs, cacheKey, legacyKeys);

    final tsKey = '${cacheKey}_ts';
    final cachedAt = prefs.getInt(tsKey) ?? 0;
    final ageMs = DateTime.now().millisecondsSinceEpoch - cachedAt;
    if (!forceRefresh &&
        diskCached.isNotEmpty &&
        ageMs < const Duration(minutes: 15).inMilliseconds) {
      _listMemCache[cacheKey] = diskCached;
      return diskCached;
    }

    // 1. Try AniList GraphQL
    final aniResults = await aniListLoader();
    if (aniResults.isNotEmpty) {
      _listMemCache[cacheKey] = aniResults;
      await prefs.setString(cacheKey, jsonEncode(aniResults));
      await prefs.setInt(tsKey, DateTime.now().millisecondsSinceEpoch);
      return aniResults;
    }

    // 2. Fallback to Jikan
    try {
      final response = await http
          .get(Uri.parse(jikanFallbackUrl))
          .timeout(const Duration(seconds: 7));
      if (response.statusCode == 200) {
        final rawData = jsonDecode(response.body)['data'] as List? ?? [];
        final parsed =
            rawData.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        if (parsed.isNotEmpty) {
          _listMemCache[cacheKey] = parsed;
          await prefs.setString(cacheKey, jsonEncode(parsed));
          await prefs.setInt(tsKey, DateTime.now().millisecondsSinceEpoch);
          return parsed;
        }
      }
    } catch (_) {}

    if (diskCached.isNotEmpty) {
      _listMemCache[cacheKey] = diskCached;
      return diskCached;
    }

    return [];
  }

  Future<List<Map<String, dynamic>>> _readFromDisk(
    SharedPreferences prefs,
    String primaryKey,
    List<String> legacyKeys,
  ) async {
    for (final key in [primaryKey, ...legacyKeys]) {
      final raw = prefs.getString(key);
      if (raw == null || raw.isEmpty) continue;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List && decoded.isNotEmpty) {
          return decoded
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
        if (decoded is Map && decoded['data'] is List) {
          return (decoded['data'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map))
              .toList();
        }
      } catch (_) {}
    }
    return [];
  }

  Future<List<Map<String, dynamic>>> readDiskCacheOnly(String cacheKey) async {
    if (_listMemCache.containsKey(cacheKey)) return _listMemCache[cacheKey]!;
    final prefs = await SharedPreferences.getInstance();
    final legacy = switch (cacheKey) {
      'home_trending_v3' => const <String>[],
      'home_seasonal_v3' => const <String>[],
      'home_upcoming_v3' => const <String>[],
      'home_toprated_v3' => const <String>[],
      _ => const <String>[],
    };
    return _readFromDisk(prefs, cacheKey, legacy);
  }

  static const Map<int, String> _genreIdToName = {
    1: 'Action',
    2: 'Adventure',
    4: 'Comedy',
    7: 'Mystery',
    8: 'Drama',
    10: 'Fantasy',
    22: 'Romance',
    24: 'Sci-Fi',
    30: 'Sports',
    36: 'Slice of Life',
    37: 'Supernatural',
    40: 'Psychological',
    41: 'Thriller',
  };
}
