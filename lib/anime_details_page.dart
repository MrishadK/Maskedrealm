import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import 'constants.dart';
import 'providers/vault_provider.dart';
import 'repositories/anime_repository.dart';
import 'theme/app_theme.dart';
import 'widgets/otaku_widgets.dart';

class AnimeDetailsPage extends StatefulWidget {
  final Map<String, dynamic> anime;
  final bool isFromCollection;
  final String? heroTag;

  const AnimeDetailsPage({
    super.key,
    required this.anime,
    this.isFromCollection = false,
    this.heroTag,
  });

  @override
  State<AnimeDetailsPage> createState() => _AnimeDetailsPageState();
}

class _AnimeDetailsPageState extends State<AnimeDetailsPage> {
  late Map<String, dynamic> _data;
  bool _isLoadingDetails = true;
  bool _isSaving = false;
  bool _justSaved = false;
  bool _isSynopsisExpanded = false;

  bool _isInLibrary = false;
  int? _vaultRowId;

  String _status = 'Watching';
  String _selectedAddStatus = 'Watching';
  int _rating = 0;
  int _currentSeason = 1;
  int _currentEpisode = 1;
  int _totalEpisodes = 0;

  String _synopsis = '';
  double _globalScore = 0.0;
  String _seasonYear = '';
  bool _isCurrentlyAiring = false;
  String? _broadcastSchedule;

  List<Map<String, dynamic>> _characters = [];
  List<Map<String, dynamic>> _similar = [];

  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _data = Map<String, dynamic>.from(widget.anime);
    _syncFromVault();
    _fetchRichDetails();
  }

  void _syncFromVault() {
    final vault = context.read<VaultProvider>();
    final title = (_data['title_english'] ?? _data['title'] ?? '').toString();
    final match = vault.findInVault(malId: _data['mal_id'], title: title);

    if (match != null) {
      _isInLibrary = true;
      _vaultRowId = match['id'] as int?;
      _status = (match['status'] ?? 'Watching').toString();
      _rating = (match['rating'] as int?) ?? 0;
      _currentSeason = (match['season'] as int?) ?? 1;
      _currentEpisode = (match['episode'] as int?) ?? 1;
    } else if (widget.isFromCollection) {
      _isInLibrary = true;
      _vaultRowId = widget.anime['id'] as int?;
      _status = (widget.anime['status'] ?? 'Watching').toString();
      _rating = (widget.anime['rating'] as int?) ?? 0;
      _currentSeason = (widget.anime['season'] as int?) ?? 1;
      _currentEpisode = (widget.anime['episode'] as int?) ?? 1;
    }

    _totalEpisodes = (_data['episodes'] as int?) ??
        vault.getTotalEpisodes(malId: _data['mal_id'], title: title) ??
        0;
    _synopsis = (_data['synopsis'] ?? '')
        .toString()
        .replaceAll('[Written by MAL Rewrite]', '')
        .trim();
    _globalScore = (_data['score'] as num?)?.toDouble() ?? 0.0;
  }

  @override
  void dispose() {
    if (_isInLibrary && _debounce?.isActive == true) {
      _debounce!.cancel();
      _performSaveNow();
    }
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _fetchRichDetails() async {
    final repo = AnimeRepository.instance;
    final int? malId = _data['mal_id'] as int?;
    final int? anilistId = _data['anilist_id'] as int?;
    final String rawTitle =
        (_data['title_english'] ?? _data['title'] ?? '').toString();

    final fullData = await repo.getAnimeDetails(
      malId: malId,
      anilistId: anilistId,
      title: rawTitle,
    );

    if (!mounted) return;

    if (fullData != null) {
      final embeddedChars =
          fullData['_embedded_characters'] as List<Map<String, dynamic>>? ?? [];
      final embeddedRecs =
          fullData['_embedded_recommendations'] as List<Map<String, dynamic>>? ??
              [];

      setState(() {
        _data = {..._data, ...fullData};
        _totalEpisodes = (_data['episodes'] as int?) ?? _totalEpisodes;
        _synopsis = (_data['synopsis'] ?? '')
            .toString()
            .replaceAll('[Written by MAL Rewrite]', '')
            .trim();
        _globalScore = (_data['score'] as num?)?.toDouble() ?? _globalScore;

        final season = _data['season'];
        final year = _data['year'];
        if (season != null && year != null) {
          final s = season.toString();
          _seasonYear = '${s[0].toUpperCase()}${s.substring(1)} $year';
        } else if (_data['aired']?['string'] != null) {
          _seasonYear = _data['aired']['string'].toString();
        }

        _isCurrentlyAiring = _data['status'] == 'Currently Airing';
        if (_isCurrentlyAiring) {
          _broadcastSchedule = _data['broadcast']?['string']?.toString();
        }
        _characters = embeddedChars;
        _similar = embeddedRecs;
        _isLoadingDetails = false;
      });

      final resolvedId = _data['mal_id'] as int?;
      if (_totalEpisodes > 0) {
        context.read<VaultProvider>().rememberTotalEpisodes(
              malId: resolvedId,
              title: rawTitle,
              totalEpisodes: _totalEpisodes,
            );
      }

      if (_characters.isEmpty && resolvedId != null) {
        final chars = await repo.getAnimeCharacters(resolvedId, title: rawTitle);
        final recs =
            await repo.getAnimeRecommendations(resolvedId, title: rawTitle);
        if (mounted) {
          setState(() {
            _characters = chars;
            _similar = recs;
          });
        }
      }
    } else {
      setState(() {
        _synopsis = (_data['synopsis'] ?? '').toString().trim();
        _globalScore = (_data['score'] as num?)?.toDouble() ?? _globalScore;
        _isLoadingDetails = false;
      });
    }
  }

  Future<void> _addToLibrary() async {
    HapticFeedback.mediumImpact();
    setState(() => _isSaving = true);
    final vault = context.read<VaultProvider>();

    final inserted = await vault.addAnime(
      _data,
      status: _selectedAddStatus,
      rating: 0,
      season: 1,
      episode: _selectedAddStatus == 'Completed' && _totalEpisodes > 0
          ? _totalEpisodes
          : 1,
    );

    if (!mounted) return;
    if (inserted != null) {
      setState(() {
        _isInLibrary = true;
        _vaultRowId = inserted['id'] as int?;
        _status = (inserted['status'] ?? _selectedAddStatus).toString();
        _currentSeason = (inserted['season'] as int?) ?? 1;
        _currentEpisode = (inserted['episode'] as int?) ?? 1;
        _rating = (inserted['rating'] as int?) ?? 0;
        _isSaving = false;
      });
      showOtakuSnack(
        context,
        'Added to Vault as $_status',
        icon: Icons.bookmark_added_rounded,
        iconColor: context.otaku.success,
      );
    } else {
      setState(() => _isSaving = false);
      showOtakuSnack(
        context,
        'Failed to add to Vault. Please try again.',
        icon: Icons.error_outline_rounded,
        iconColor: context.otaku.danger,
      );
    }
  }

  Future<void> _deleteFromLibrary() async {
    final p = context.otaku;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: p.border),
        ),
        title: Text(
          'Remove from Vault?',
          style: AppTheme.displayFont(
            color: p.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'This removes the anime and your episode progress from your collection.',
          style: AppTheme.bodyFont(color: p.textSecondary, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Cancel',
              style: AppTheme.bodyFont(
                color: p.textSecondary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: p.danger,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              'Remove',
              style: AppTheme.bodyFont(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;
    final id = _vaultRowId;
    if (id == null) return;

    final ok = await context.read<VaultProvider>().deleteAnime(id);
    if (!mounted) return;
    if (ok) {
      setState(() {
        _isInLibrary = false;
        _vaultRowId = null;
      });
      showOtakuSnack(
        context,
        'Removed from Vault',
        icon: Icons.delete_outline_rounded,
        iconColor: p.textSecondary,
      );
    }
  }

  void _triggerAutoSave() {
    _debounce?.cancel();
    setState(() {
      _isSaving = true;
      _justSaved = false;
    });
    _debounce = Timer(const Duration(milliseconds: 550), _performSaveNow);
  }

  Future<void> _performSaveNow() async {
    final id = _vaultRowId;
    if (id == null) return;
    final ok = await context.read<VaultProvider>().updateAnime(
          id,
          status: _status,
          rating: _rating,
          season: _currentSeason,
          episode: _currentEpisode,
        );
    if (mounted) {
      setState(() {
        _isSaving = false;
        _justSaved = ok;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.otaku;
    final isMovie = (_data['type'] ?? 'TV') == 'Movie';
    final title =
        (_data['title_english'] ?? _data['title'] ?? 'Unknown').toString();
    final posterUrl = (_data['poster_url'] ??
            _data['images']?['jpg']?['large_image_url'] ??
            '')
        .toString();
    final heroTag =
        widget.heroTag ?? 'hero_detail_${_data['mal_id'] ?? _data['id'] ?? title}';

    return Scaffold(
      backgroundColor: p.bg,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: p.bg,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            leading: Padding(
              padding: const EdgeInsets.all(8.0),
              child: GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  decoration: BoxDecoration(
                    color: p.card,
                    shape: BoxShape.circle,
                    border: Border.all(color: p.border),
                  ),
                  child: Icon(
                    Icons.arrow_back_rounded,
                    color: p.textPrimary,
                    size: 20,
                  ),
                ),
              ),
            ),
            actions: [
              if (_isInLibrary)
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: GestureDetector(
                    onTap: _deleteFromLibrary,
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: p.card,
                        shape: BoxShape.circle,
                        border: Border.all(color: p.border),
                      ),
                      child: Icon(
                        Icons.delete_outline_rounded,
                        color: p.danger,
                        size: 20,
                      ),
                    ),
                  ),
                ),
            ],
          ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Framed 2:3 Hero Poster + Editorial Title Header
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: p.border),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.14),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Hero(
                          tag: heroTag,
                          child: OtakuPosterImage(
                            imageUrl: posterUrl,
                            width: 126,
                            height: 186,
                            borderRadius: BorderRadius.circular(19),
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (_isInLibrary) ...[
                              OtakuStatusPill(status: _status, compact: true),
                              const SizedBox(height: 8),
                            ],
                            Text(
                              title,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.displayFont(
                                fontSize: 21,
                                fontWeight: FontWeight.w900,
                                color: p.textPrimary,
                                height: 1.18,
                              ),
                            ).animate().fadeIn(duration: 220.ms),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (_globalScore > 0)
                                  _metaTag(
                                    p,
                                    Icons.star_rounded,
                                    p.gold,
                                    _globalScore.toStringAsFixed(1),
                                  ),
                                if (_seasonYear.isNotEmpty)
                                  _metaTag(
                                    p,
                                    Icons.event_rounded,
                                    p.textSecondary,
                                    _seasonYear,
                                  ),
                                if (_data['type'] != null)
                                  _metaTag(
                                    p,
                                    Icons.movie_filter_rounded,
                                    p.accent,
                                    _data['type'].toString(),
                                  ),
                                if (_totalEpisodes > 0)
                                  _metaTag(
                                    p,
                                    Icons.playlist_play_rounded,
                                    p.accent,
                                    '$_totalEpisodes eps',
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 20),

                  if (_isCurrentlyAiring && _broadcastSchedule != null)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      margin: const EdgeInsets.only(bottom: 20),
                      decoration: BoxDecoration(
                        color: p.info.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: p.info.withValues(alpha: 0.3),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.live_tv_rounded, color: p.info, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Airing: $_broadcastSchedule',
                              style: AppTheme.bodyFont(
                                color: p.info,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Tracking Studio or Add CTA — always available immediately!
                  if (!_isInLibrary)
                    _buildAddStudio(p)
                  else
                    _buildTrackingStudio(p, isMovie),

                  if (_synopsis.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    Text(
                      'Synopsis',
                      style: AppTheme.displayFont(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    GestureDetector(
                      onTap: () => setState(
                        () => _isSynopsisExpanded = !_isSynopsisExpanded,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AnimatedSize(
                            duration: const Duration(milliseconds: 240),
                            child: Text(
                              _synopsis,
                              style: AppTheme.bodyFont(
                                color: p.textSecondary,
                                fontSize: 13.8,
                                height: 1.65,
                              ),
                              maxLines: _isSynopsisExpanded ? null : 4,
                              overflow: _isSynopsisExpanded
                                  ? null
                                  : TextOverflow.fade,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _isSynopsisExpanded ? 'Show less' : 'Read more',
                            style: AppTheme.bodyFont(
                              color: p.accent,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),
                  _buildDetailsGrid(p),

                  if (_isLoadingDetails)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: p.accent,
                            strokeWidth: 2,
                          ),
                        ),
                      ),
                    ),

                  if (_characters.isNotEmpty) ...[
                    const SizedBox(height: 26),
                    _buildCharactersStrip(p),
                  ],

                  if (_similar.isNotEmpty) ...[
                    const SizedBox(height: 26),
                    _buildSimilarStrip(p),
                  ],

                  const SizedBox(height: 48),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metaTag(OtakuPalette p, IconData icon, Color iconColor, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: iconColor, size: 14),
          const SizedBox(width: 6),
          Text(
            text,
            style: AppTheme.bodyFont(
              color: p.textPrimary,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAddStudio(OtakuPalette p) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Add to your Vault',
            style: AppTheme.displayFont(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['Watching', 'Planned', 'Completed', 'Waiting'].map((s) {
                final selected = _selectedAddStatus == s;
                final color = statusColor(s);
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _selectedAddStatus = s);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? color.withValues(alpha: 0.16)
                            : p.cardElevated,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected ? color : p.border,
                        ),
                      ),
                      child: Text(
                        s,
                        style: AppTheme.bodyFont(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: selected ? color : p.textSecondary,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 16),
          OtakuPressable(
            haptic: true,
            onTap: _isSaving ? null : _addToLibrary,
            child: Container(
              width: double.infinity,
              height: 54,
              decoration: BoxDecoration(
                color: p.accent,
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.center,
              child: _isSaving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    )
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.bookmark_add_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Add as $_selectedAddStatus',
                          style: AppTheme.bodyFont(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTrackingStudio(OtakuPalette p, bool isMovie) {
    final double epProgress = _totalEpisodes > 0
        ? (_currentEpisode / _totalEpisodes).clamp(0.0, 1.0)
        : 0.0;

    return Container(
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
              Text(
                'Tracking Studio',
                style: AppTheme.displayFont(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: p.textPrimary,
                ),
              ),
              const Spacer(),
              if (_isSaving)
                Text(
                  'Saving...',
                  style: AppTheme.bodyFont(
                    fontSize: 11.5,
                    color: p.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                )
              else if (_justSaved)
                Row(
                  children: [
                    Icon(Icons.check_circle_rounded,
                        size: 14, color: p.success),
                    const SizedBox(width: 4),
                    Text(
                      'Saved',
                      style: AppTheme.bodyFont(
                        fontSize: 11.5,
                        color: p.success,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 14),

          // Status chips
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: kAnimeStatuses.map((s) {
              final selected = _status == s;
              final color = statusColor(s);
              return GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() {
                    _status = s;
                    if (s == 'Completed' && _totalEpisodes > 0) {
                      _currentEpisode = _totalEpisodes;
                    }
                  });
                  _triggerAutoSave();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? color.withValues(alpha: 0.16)
                        : p.cardElevated,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: selected ? color : p.border),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        statusIcon(s),
                        size: 14,
                        color: selected ? color : p.textMuted,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        s,
                        style: AppTheme.bodyFont(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: selected ? color : p.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 18),
          Divider(color: p.border, height: 1),
          const SizedBox(height: 16),

          // Star rating bar
          Row(
            children: [
              Expanded(
                child: Text(
                  'Your Rating',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyFont(
                    color: p.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              ...List.generate(5, (i) {
                final starIndex = i + 1;
                final filled = starIndex <= _rating;
                return GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() {
                      _rating = _rating == starIndex ? 0 : starIndex;
                    });
                    _triggerAutoSave();
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2.5),
                    child: Icon(
                      filled ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: filled ? p.gold : p.textMuted,
                      size: 25,
                    ),
                  ),
                );
              }),
            ],
          ),

          if (!isMovie) ...[
            const SizedBox(height: 16),
            Divider(color: p.border, height: 1),
            const SizedBox(height: 16),
            _buildStepper(
              p: p,
              label: 'Season',
              displayText: 'Season $_currentSeason',
              onDecrement: _currentSeason > 1
                  ? () {
                      HapticFeedback.lightImpact();
                      setState(() {
                        _currentSeason--;
                        _currentEpisode = 1;
                      });
                      _triggerAutoSave();
                    }
                  : null,
              onIncrement: () {
                HapticFeedback.lightImpact();
                setState(() {
                  _currentSeason++;
                  _currentEpisode = 1;
                });
                _triggerAutoSave();
              },
            ),
            const SizedBox(height: 12),
            _buildStepper(
              p: p,
              label: 'Episode',
              displayText: _totalEpisodes > 0
                  ? '$_currentEpisode / $_totalEpisodes'
                  : 'Ep $_currentEpisode',
              onDecrement: _currentEpisode > 1
                  ? () {
                      HapticFeedback.lightImpact();
                      setState(() => _currentEpisode--);
                      _triggerAutoSave();
                    }
                  : null,
              onIncrement: () {
                HapticFeedback.lightImpact();
                setState(() {
                  _currentEpisode++;
                  if (_totalEpisodes > 0 && _currentEpisode >= _totalEpisodes) {
                    _status = 'Completed';
                  }
                });
                _triggerAutoSave();
              },
            ),
            if (_totalEpisodes > 0) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: LinearProgressIndicator(
                  value: epProgress,
                  minHeight: 6,
                  backgroundColor: p.surface,
                  valueColor: AlwaysStoppedAnimation(statusColor(_status)),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildStepper({
    required OtakuPalette p,
    required String label,
    required String displayText,
    VoidCallback? onDecrement,
    required VoidCallback onIncrement,
  }) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.bodyFont(
              color: p.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        _stepBtn(p, Icons.remove_rounded, onDecrement),
        Container(
          constraints: const BoxConstraints(minWidth: 92),
          margin: const EdgeInsets.symmetric(horizontal: 8),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: p.cardElevated,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.border),
          ),
          alignment: Alignment.center,
          child: Text(
            displayText,
            style: AppTheme.bodyFont(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
        ),
        _stepBtn(p, Icons.add_rounded, onIncrement),
      ],
    );
  }

  Widget _stepBtn(OtakuPalette p, IconData icon, VoidCallback? onTap) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: enabled ? p.accent : p.surface,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          icon,
          size: 18,
          color: enabled ? Colors.white : p.textMuted,
        ),
      ),
    );
  }

  Widget _buildDetailsGrid(OtakuPalette p) {
    final genres =
        (_data['genres'] as List?)?.map((g) => g['name'].toString()).toList() ??
            [];
    final studios = (_data['studios'] as List?)
            ?.map((s) => s['name'].toString())
            .toList() ??
        [];
    final episodes = _data['episodes'];
    final duration = _data['duration'];
    final source = _data['source'];
    final rating = _data['rating'];
    final rank = _data['rank'];

    return Container(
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
          Text(
            'Information',
            style: AppTheme.displayFont(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          if (genres.isNotEmpty) ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: genres
                  .map(
                    (g) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: p.accentSecondary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        g,
                        style: AppTheme.bodyFont(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: p.accentSecondary,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 14),
          ],
          if (studios.isNotEmpty) _detailRow(p, 'Studio', studios.join(', ')),
          if (episodes != null) _detailRow(p, 'Episodes', '$episodes'),
          if (duration != null) _detailRow(p, 'Duration', '$duration'),
          if (source != null) _detailRow(p, 'Source', '$source'),
          if (rank != null) _detailRow(p, 'MAL Rank', '#$rank'),
          if (rating != null) _detailRow(p, 'Age Rating', '$rating'),
        ],
      ),
    );
  }

  Widget _detailRow(OtakuPalette p, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: AppTheme.bodyFont(
                color: p.textMuted,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: AppTheme.bodyFont(
                color: p.textPrimary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCharactersStrip(OtakuPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Characters',
          style: AppTheme.displayFont(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 146,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _characters.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final entry = _characters[index];
              final char = entry['character'] as Map<String, dynamic>? ?? {};
              final role = (entry['role'] ?? '').toString();
              final img =
                  char['images']?['jpg']?['image_url']?.toString() ?? '';

              return SizedBox(
                width: 88,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    OtakuPosterImage(
                      imageUrl: img,
                      width: 88,
                      height: 98,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      (char['name'] ?? '').toString(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.bodyFont(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: p.textPrimary,
                      ),
                    ),
                    Text(
                      role,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.bodyFont(
                        fontSize: 10,
                        color: p.textMuted,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSimilarStrip(OtakuPalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Similar Anime',
          style: AppTheme.displayFont(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: p.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 200,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: _similar.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) {
              final rec = _similar[index];
              final entry = rec['entry'] as Map<String, dynamic>? ?? {};
              final title = (entry['title'] ?? 'Unknown').toString();
              final poster = entry['images']?['jpg']?['large_image_url']
                      ?.toString() ??
                  entry['images']?['jpg']?['image_url']?.toString() ??
                  '';
              final simTag = 'hero_sim_${index}_${entry['mal_id']}';

              return OtakuPressable(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AnimeDetailsPage(
                        heroTag: simTag,
                        anime: {
                          'mal_id': entry['mal_id'],
                          'title': title,
                          'poster_url': poster,
                        },
                      ),
                    ),
                  );
                },
                child: SizedBox(
                  width: 116,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Hero(
                          tag: simTag,
                          child: OtakuPosterImage(
                            imageUrl: poster,
                            width: 116,
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.bodyFont(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
