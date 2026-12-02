import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../repositories/vault_repository.dart';
import '../utils/title_utils.dart';

enum VaultSortMode { recent, title, rating, episodes }

class VaultProvider extends ChangeNotifier {
  final VaultRepository _repository = VaultRepository();

  List<Map<String, dynamic>> _allAnime = [];
  List<Map<String, dynamic>> _displayList = [];
  bool _isLoading = false;
  bool _hasLoadedOnce = false;

  // Local cache of total episode counts (keyed by mal_id or normalized title)
  Map<String, int> _knownTotalEpisodes = {};

  // Filters & View Preferences
  String _selectedStatus = 'All';
  String _selectedGenre = 'All';
  List<String> _availableGenres = ['All'];
  String _searchQuery = '';
  VaultSortMode _sortMode = VaultSortMode.recent;
  bool _isGridView = false;

  List<Map<String, dynamic>> get displayList => _displayList;
  List<Map<String, dynamic>> get allAnime => _allAnime;
  bool get isLoading => _isLoading;
  bool get hasLoadedOnce => _hasLoadedOnce;

  String get selectedStatus => _selectedStatus;
  String get selectedGenre => _selectedGenre;
  List<String> get availableGenres => _availableGenres;
  String get searchQuery => _searchQuery;
  VaultSortMode get sortMode => _sortMode;
  bool get isGridView => _isGridView;

  Future<void> init() async {
    await _loadPrefs();
    await fetchVault();
  }

  Future<void> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    _isGridView = prefs.getBool('vault_grid_view') ?? false;
    final rawTotals = prefs.getString('vault_total_eps_map');
    if (rawTotals != null) {
      try {
        final map = jsonDecode(rawTotals) as Map<String, dynamic>;
        _knownTotalEpisodes =
            map.map((k, v) => MapEntry(k, (v as num).toInt()));
      } catch (_) {}
    }
  }

  Future<void> toggleViewMode() async {
    _isGridView = !_isGridView;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('vault_grid_view', _isGridView);
  }

  void setSortMode(VaultSortMode mode) {
    _sortMode = mode;
    _runFilter();
  }

  String _totalEpKey({dynamic malId, String? title}) {
    if (malId != null) return 'mal_$malId';
    return 't_${TitleUtils.normalize(title ?? '').toLowerCase()}';
  }

  int? getTotalEpisodes({dynamic malId, String? title}) {
    if (malId != null) {
      final byId = _knownTotalEpisodes['mal_$malId'];
      if (byId != null && byId > 0) return byId;
    }
    if (title != null && title.isNotEmpty) {
      final byTitle =
          _knownTotalEpisodes['t_${TitleUtils.normalize(title).toLowerCase()}'];
      if (byTitle != null && byTitle > 0) return byTitle;
    }
    return null;
  }

  Future<void> rememberTotalEpisodes({
    dynamic malId,
    String? title,
    int? totalEpisodes,
  }) async {
    if (totalEpisodes == null || totalEpisodes <= 0) return;
    bool changed = false;
    if (malId != null && _knownTotalEpisodes['mal_$malId'] != totalEpisodes) {
      _knownTotalEpisodes['mal_$malId'] = totalEpisodes;
      changed = true;
    }
    if (title != null && title.isNotEmpty) {
      final key = _totalEpKey(title: title);
      if (_knownTotalEpisodes[key] != totalEpisodes) {
        _knownTotalEpisodes[key] = totalEpisodes;
        changed = true;
      }
    }
    if (changed) {
      notifyListeners();
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'vault_total_eps_map',
        jsonEncode(_knownTotalEpisodes),
      );
    }
  }

  Future<void> fetchVault() async {
    if (!_hasLoadedOnce) {
      _isLoading = true;
      notifyListeners();
    }

    final fetched = await _repository.fetchUserAnime();
    _allAnime = fetched;
    _hasLoadedOnce = true;
    _isLoading = false;
    _extractGenres();
    _runFilter();
  }

  void clearOnSignOut() {
    _allAnime = [];
    _displayList = [];
    _availableGenres = ['All'];
    _hasLoadedOnce = false;
    _isLoading = false;
    notifyListeners();
  }

  Map<String, dynamic>? findInVault({dynamic malId, String? title}) {
    final normalizedTarget =
        title != null ? TitleUtils.normalize(title).toLowerCase() : null;

    for (final item in _allAnime) {
      if (malId != null && item['mal_id'] != null && item['mal_id'] == malId) {
        return item;
      }
      if (normalizedTarget != null && normalizedTarget.isNotEmpty) {
        final itemNorm =
            TitleUtils.normalize((item['title'] ?? '').toString()).toLowerCase();
        if (itemNorm == normalizedTarget ||
            (item['title'] ?? '').toString().toLowerCase() ==
                (title ?? '').toLowerCase()) {
          return item;
        }
      }
    }
    return null;
  }

  bool isInVault({dynamic malId, String? title}) =>
      findInVault(malId: malId, title: title) != null;

  void _extractGenres() {
    final Set<String> genres = {'All'};
    for (final anime in _allAnime) {
      final g = anime['genre'];
      if (g != null && g.toString().trim().isNotEmpty) {
        for (final part in g.toString().split(',')) {
          final clean = part.trim();
          if (clean.isNotEmpty) genres.add(clean);
        }
      }
    }
    final list = genres.toList()..sort();
    // Keep 'All' first
    list.remove('All');
    _availableGenres = ['All', ...list];
    if (!_availableGenres.contains(_selectedGenre)) {
      _selectedGenre = 'All';
    }
  }

  void setSearchQuery(String query) {
    _searchQuery = query.toLowerCase();
    _runFilter();
  }

  void setStatusFilter(String status) {
    _selectedStatus = status;
    _runFilter();
  }

  void setGenreFilter(String genre) {
    _selectedGenre = genre;
    _runFilter();
  }

  void resetFilters() {
    _selectedStatus = 'All';
    _selectedGenre = 'All';
    _searchQuery = '';
    _runFilter();
  }

  void _runFilter() {
    final filtered = _allAnime.where((anime) {
      final title = (anime['title'] ?? '').toString().toLowerCase();
      final matchesSearch = _searchQuery.isEmpty || title.contains(_searchQuery);
      final matchesStatus =
          _selectedStatus == 'All' || anime['status'] == _selectedStatus;
      final animeGenres = (anime['genre'] ?? '').toString().toLowerCase();
      final matchesGenre = _selectedGenre == 'All' ||
          animeGenres.contains(_selectedGenre.toLowerCase());
      return matchesSearch && matchesStatus && matchesGenre;
    }).toList();

    switch (_sortMode) {
      case VaultSortMode.title:
        filtered.sort((a, b) => (a['title'] ?? '')
            .toString()
            .toLowerCase()
            .compareTo((b['title'] ?? '').toString().toLowerCase()));
      case VaultSortMode.rating:
        filtered.sort(
            (a, b) => ((b['rating'] as int?) ?? 0).compareTo((a['rating'] as int?) ?? 0));
      case VaultSortMode.episodes:
        filtered.sort(
            (a, b) => ((b['episode'] as int?) ?? 0).compareTo((a['episode'] as int?) ?? 0));
      case VaultSortMode.recent:
        break; // Already sorted by created_at desc from Supabase
    }

    _displayList = filtered;
    notifyListeners();
  }

  Future<Map<String, dynamic>?> addAnime(
    Map<String, dynamic> animeData, {
    String status = 'Watching',
    int rating = 0,
    int season = 1,
    int episode = 1,
  }) async {
    final totalEps = animeData['episodes'] as int?;
    if (totalEps != null && totalEps > 0) {
      await rememberTotalEpisodes(
        malId: animeData['mal_id'],
        title: (animeData['title_english'] ?? animeData['title'])?.toString(),
        totalEpisodes: totalEps,
      );
    }

    final inserted = await _repository.addToVault(
      animeData,
      status: status,
      rating: rating,
      season: season,
      episode: episode,
    );

    if (inserted != null) {
      final existingIdx = _allAnime.indexWhere((a) => a['id'] == inserted['id']);
      if (existingIdx == -1) {
        _allAnime = [inserted, ..._allAnime];
      } else {
        _allAnime[existingIdx] = inserted;
      }
      _extractGenres();
      _runFilter();
    }
    return inserted;
  }

  /// Optimistically updates anime progress and syncs to Supabase.
  Future<bool> updateAnime(
    int id, {
    required String status,
    required int rating,
    required int season,
    required int episode,
  }) async {
    final idx = _allAnime.indexWhere((a) => a['id'] == id);
    Map<String, dynamic>? previous;

    if (idx != -1) {
      previous = Map<String, dynamic>.from(_allAnime[idx]);
      _allAnime[idx] = {
        ..._allAnime[idx],
        'status': status,
        'rating': rating,
        'season': season,
        'episode': episode,
      };
      _runFilter();
    }

    final ok = await _repository.updateAnimeProgress(
      id,
      status: status,
      rating: rating,
      season: season,
      episode: episode,
    );

    if (!ok && previous != null && idx != -1) {
      _allAnime[idx] = previous;
      _runFilter();
    }
    return ok;
  }

  /// One-tap +1 episode directly from Vault cards.
  Future<bool> incrementEpisode(Map<String, dynamic> anime) async {
    final id = anime['id'] as int?;
    if (id == null) return false;

    final currentEp = (anime['episode'] as int?) ?? 1;
    final currentSeason = (anime['season'] as int?) ?? 1;
    final currentRating = (anime['rating'] as int?) ?? 0;
    String nextStatus = (anime['status'] ?? 'Watching').toString();
    final nextEp = currentEp + 1;

    final totalEps = getTotalEpisodes(
      malId: anime['mal_id'],
      title: anime['title']?.toString(),
    );
    if (totalEps != null && totalEps > 0 && nextEp >= totalEps) {
      nextStatus = 'Completed';
    } else if (nextStatus == 'Planned') {
      nextStatus = 'Watching';
    }

    return updateAnime(
      id,
      status: nextStatus,
      rating: currentRating,
      season: currentSeason,
      episode: nextEp,
    );
  }

  /// Optimistically deletes anime and allows rollback if DB call fails.
  Future<bool> deleteAnime(int id) async {
    final idx = _allAnime.indexWhere((a) => a['id'] == id);
    if (idx == -1) return false;

    final removed = _allAnime.removeAt(idx);
    _extractGenres();
    _runFilter();

    final ok = await _repository.deleteFromVault(id);
    if (!ok) {
      _allAnime.insert(idx, removed);
      _extractGenres();
      _runFilter();
    }
    return ok;
  }

  // ─── DERIVED STATS FOR VAULT & PROFILE ──────────────────────────────────────
  int countForStatus(String status) {
    if (status == 'All') return _allAnime.length;
    return _allAnime.where((a) => a['status'] == status).length;
  }

  int get totalShows => _allAnime.length;

  int get totalEpisodes {
    int sum = 0;
    for (final a in _allAnime) {
      sum += (a['episode'] as int?) ?? 0;
    }
    return sum;
  }

  int get totalMinutes => totalEpisodes * 24;

  double get averageRating {
    final rated = _allAnime
        .map((a) => (a['rating'] as int?) ?? 0)
        .where((r) => r > 0)
        .toList();
    if (rated.isEmpty) return 0.0;
    return rated.reduce((a, b) => a + b) / rated.length;
  }

  Map<String, int> get genreBreakdown {
    final counts = <String, int>{};
    for (final a in _allAnime) {
      final raw = (a['genre'] ?? '').toString().trim();
      if (raw.isEmpty || raw == 'Unknown') continue;
      for (final part in raw.split(',')) {
        final clean = part.trim();
        if (clean.isNotEmpty) {
          counts[clean] = (counts[clean] ?? 0) + 1;
        }
      }
    }
    return counts;
  }
}
