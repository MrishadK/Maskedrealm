import 'package:supabase_flutter/supabase_flutter.dart';
import '../utils/title_utils.dart';

class VaultRepository {
  SupabaseClient? get _supabaseOrNull {
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> fetchUserAnime() async {
    final supabase = _supabaseOrNull;
    final user = supabase?.auth.currentUser;
    if (supabase == null || user == null) return [];

    try {
      final response = await supabase
          .from('anime')
          .select()
          .eq('user_id', user.id)
          .order('created_at', ascending: false);

      return List<Map<String, dynamic>>.from(response);
    } catch (_) {
      return [];
    }
  }

  Future<Map<String, dynamic>?> addToVault(
    Map<String, dynamic> animeData, {
    String status = 'Watching',
    int rating = 0,
    int season = 1,
    int episode = 1,
  }) async {
    final supabase = _supabaseOrNull;
    final user = supabase?.auth.currentUser;
    if (supabase == null || user == null) return null;

    final rawTitle =
        (animeData['title_english'] ?? animeData['title'] ?? 'Unknown')
            .toString();
    final cleanTitle = TitleUtils.normalize(rawTitle);
    final malId = animeData['mal_id'];

    try {
      // Check duplicates by mal_id or normalized title
      Map<String, dynamic>? existing;
      if (malId != null) {
        existing = await supabase
            .from('anime')
            .select()
            .eq('user_id', user.id)
            .eq('mal_id', malId)
            .maybeSingle();
      }
      existing ??= await supabase
          .from('anime')
          .select()
          .eq('user_id', user.id)
          .ilike('title', cleanTitle)
          .maybeSingle();

      if (existing != null) return existing;

      final posterUrl = animeData['poster_url'] ??
          animeData['images']?['jpg']?['large_image_url'] ??
          animeData['images']?['jpg']?['image_url'] ??
          '';

      String genre = 'Anime';
      if (animeData['genre'] != null &&
          animeData['genre'].toString().trim().isNotEmpty) {
        genre = animeData['genre'].toString();
      } else if (animeData['genres'] is List &&
          (animeData['genres'] as List).isNotEmpty) {
        genre = (animeData['genres'] as List).first['name']?.toString() ?? 'Anime';
      }

      final payload = {
        'user_id': user.id,
        'title': cleanTitle.isNotEmpty ? cleanTitle : rawTitle,
        'poster_url': posterUrl,
        'status': status,
        'rating': rating,
        'season': season,
        'episode': episode,
        'type': animeData['type'] ?? 'TV',
        'genre': genre,
        'mal_id': malId,
      };

      final inserted =
          await supabase.from('anime').insert(payload).select().single();
      return Map<String, dynamic>.from(inserted);
    } catch (_) {
      return null;
    }
  }

  Future<bool> updateAnimeProgress(
    int id, {
    required String status,
    required int rating,
    required int season,
    required int episode,
  }) async {
    final supabase = _supabaseOrNull;
    final user = supabase?.auth.currentUser;
    if (supabase == null || user == null) return false;
    try {
      await supabase
          .from('anime')
          .update({
            'status': status,
            'rating': rating,
            'season': season,
            'episode': episode,
          })
          .eq('id', id)
          .eq('user_id', user.id);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> deleteFromVault(int id) async {
    final supabase = _supabaseOrNull;
    final user = supabase?.auth.currentUser;
    if (supabase == null || user == null) return false;
    try {
      await supabase
          .from('anime')
          .delete()
          .eq('id', id)
          .eq('user_id', user.id);
      return true;
    } catch (_) {
      return false;
    }
  }
}
