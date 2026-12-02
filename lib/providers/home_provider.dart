import 'dart:async';
import 'package:flutter/material.dart';
import '../repositories/anime_repository.dart';

class HomeProvider extends ChangeNotifier {
  final AnimeRepository _repository = AnimeRepository.instance;

  List<Map<String, dynamic>> _trending = [];
  List<Map<String, dynamic>> _seasonal = [];
  List<Map<String, dynamic>> _upcoming = [];
  List<Map<String, dynamic>> _topRated = [];
  List<Map<String, dynamic>> _genreAnime = [];

  bool _isLoading = true;
  bool _isGenreLoading = false;
  int? _selectedGenreId;
  String _selectedGenreLabel = 'All';

  // Search state
  List<Map<String, dynamic>> _searchResults = [];
  bool _isSearching = false;
  bool _isSearchLoading = false;
  String _searchQuery = '';
  String _searchTypeFilter = 'All';
  int _searchEpoch = 0;

  List<Map<String, dynamic>> get trending => _trending;
  List<Map<String, dynamic>> get seasonal => _seasonal;
  List<Map<String, dynamic>> get upcoming => _upcoming;
  List<Map<String, dynamic>> get topRated => _topRated;
  List<Map<String, dynamic>> get genreAnime => _genreAnime;

  bool get isLoading => _isLoading;
  bool get isGenreLoading => _isGenreLoading;
  int? get selectedGenreId => _selectedGenreId;
  String get selectedGenreLabel => _selectedGenreLabel;

  List<Map<String, dynamic>> get searchResults => _searchResults;
  bool get isSearching => _isSearching;
  bool get isSearchLoading => _isSearchLoading;
  String get searchQuery => _searchQuery;
  String get searchTypeFilter => _searchTypeFilter;

  Future<void> initLoad() async {
    // Hydrate from disk cache immediately for zero-jank first paint
    final cachedTrending =
        await _repository.readDiskCacheOnly('home_trending_v4');
    final cachedSeasonal =
        await _repository.readDiskCacheOnly('home_seasonal_v4');
    final cachedUpcoming =
        await _repository.readDiskCacheOnly('home_upcoming_v4');
    final cachedTopRated =
        await _repository.readDiskCacheOnly('home_toprated_v4');

    if (cachedTrending.isNotEmpty) {
      _trending = cachedTrending;
      _seasonal = cachedSeasonal;
      _upcoming = cachedUpcoming;
      _topRated = cachedTopRated;
      _isLoading = false;
      notifyListeners();
    }

    await fetchHomeData();
  }

  Future<void> fetchHomeData({bool forceRefresh = false}) async {
    if (_trending.isEmpty) {
      _isLoading = true;
      notifyListeners();
    }

    try {
      final results = await Future.wait([
        _repository.getTrendingAnime(forceRefresh: forceRefresh),
        _repository.getSeasonalAnime(forceRefresh: forceRefresh),
        _repository.getUpcomingAnime(forceRefresh: forceRefresh),
        _repository.getTopRatedAnime(forceRefresh: forceRefresh),
      ]);

      if (results[0].isNotEmpty) _trending = results[0];
      if (results[1].isNotEmpty) _seasonal = results[1];
      if (results[2].isNotEmpty) _upcoming = results[2];
      if (results[3].isNotEmpty) _topRated = results[3];

      _isLoading = false;
      notifyListeners();
    } catch (_) {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> selectGenre(int? genreId, String label) async {
    _selectedGenreId = genreId;
    _selectedGenreLabel = label;

    if (genreId == null) {
      _genreAnime = [];
      _isGenreLoading = false;
      notifyListeners();
      return;
    }

    _isGenreLoading = true;
    notifyListeners();

    _genreAnime =
        await _repository.getAnimeByGenre(genreId, genreName: label);
    if (_selectedGenreId == genreId) {
      _isGenreLoading = false;
      notifyListeners();
    }
  }

  Future<void> searchAnime(String query, {String? typeFilter}) async {
    _searchQuery = query;
    if (typeFilter != null) _searchTypeFilter = typeFilter;

    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      _isSearching = false;
      _isSearchLoading = false;
      _searchResults = [];
      notifyListeners();
      return;
    }

    final epoch = ++_searchEpoch;
    _isSearching = true;
    _isSearchLoading = true;
    notifyListeners();

    final results = await _repository.searchAnime(
      trimmed,
      type: _searchTypeFilter,
    );

    // Prevent stale slow network calls from overwriting newer queries
    if (epoch != _searchEpoch) return;

    _searchResults = results;
    _isSearchLoading = false;
    notifyListeners();
  }

  void setSearchTypeFilter(String type) {
    _searchTypeFilter = type;
    if (_searchQuery.trim().isNotEmpty) {
      searchAnime(_searchQuery, typeFilter: type);
    } else {
      notifyListeners();
    }
  }

  void clearSearch() {
    _searchEpoch++;
    _searchQuery = '';
    _isSearching = false;
    _isSearchLoading = false;
    _searchResults = [];
    notifyListeners();
  }
}
