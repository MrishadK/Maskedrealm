import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:provider/provider.dart';

import 'anime_details_page.dart';
import 'constants.dart';
import 'providers/vault_provider.dart';
import 'recommendation_service.dart';
import 'repositories/anime_repository.dart';
import 'theme/app_theme.dart';
import 'widgets/otaku_widgets.dart';

class Dashboard extends StatefulWidget {
  const Dashboard({super.key});

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard>
    with AutomaticKeepAliveClientMixin {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  Timer? _debounce;

  @override
  bool get wantKeepAlive => true;

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), () {
      if (mounted) {
        context.read<VaultProvider>().setSearchQuery(value);
      }
    });
  }

  Future<void> _confirmDelete(Map<String, dynamic> anime) async {
    final p = context.otaku;
    final title = (anime['title'] ?? 'this anime').toString();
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
          '"$title" and your progress will be removed from your Vault.',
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
    final id = anime['id'] as int?;
    if (id == null) return;
    final ok = await context.read<VaultProvider>().deleteAnime(id);
    if (!mounted) return;
    showOtakuSnack(
      context,
      ok ? 'Removed "$title" from Vault' : 'Failed to remove "$title"',
      icon: ok ? Icons.delete_outline_rounded : Icons.error_outline_rounded,
      iconColor: ok ? p.textSecondary : p.danger,
    );
  }

  Future<void> _quickIncrement(Map<String, dynamic> anime) async {
    HapticFeedback.lightImpact();
    final vault = context.read<VaultProvider>();
    final prevEp = (anime['episode'] as int?) ?? 1;
    final ok = await vault.incrementEpisode(anime);
    if (!mounted) return;
    if (ok) {
      final total = vault.getTotalEpisodes(
        malId: anime['mal_id'],
        title: anime['title']?.toString(),
      );
      final nextEp = prevEp + 1;
      final completed = total != null && total > 0 && nextEp >= total;
      showOtakuSnack(
        context,
        completed
            ? '${anime['title']} marked Completed!'
            : '${anime['title']} · Episode $nextEp',
        icon: completed
            ? Icons.celebration_rounded
            : Icons.plus_one_rounded,
        iconColor: context.otaku.success,
      );
    }
  }

  void _openAddDialog() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AddAnimeSheet(
        onOpenDetails: (mapped) {
          _navigateToDetails(
            mapped,
            isFromCollection: false,
            heroTag: 'hero_add_${mapped['mal_id'] ?? mapped['title']}',
          );
        },
      ),
    );
  }

  void _openRecommendations(List<Map<String, dynamic>> userList) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _RecommendationsSheet(
        userAnimeList: userList,
        onOpenDetails: (mapped) {
          Navigator.pop(context);
          _navigateToDetails(
            mapped,
            isFromCollection: false,
            heroTag: 'hero_rec_${mapped['mal_id'] ?? mapped['title']}',
          );
        },
      ),
    );
  }

  void _navigateToDetails(
    Map<String, dynamic> anime, {
    required bool isFromCollection,
    required String heroTag,
  }) {
    FocusScope.of(context).unfocus();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AnimeDetailsPage(
          anime: anime,
          isFromCollection: isFromCollection,
          heroTag: heroTag,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = context.otaku;
    final vault = context.watch<VaultProvider>();

    return Scaffold(
      backgroundColor: p.bg,
      floatingActionButton: Padding(
        padding: const EdgeInsets.only(bottom: 84),
        child: FloatingActionButton.extended(
          onPressed: _openAddDialog,
          backgroundColor: p.accent,
          foregroundColor: Colors.white,
          elevation: 6,
          icon: const Icon(Icons.add_rounded),
          label: Text(
            'Add Anime',
            style: AppTheme.bodyFont(
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
              color: Colors.white,
            ),
          ),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: p.accent,
          backgroundColor: p.card,
          onRefresh: vault.fetchVault,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverToBoxAdapter(child: _buildHeader(p, vault)),
              SliverToBoxAdapter(child: _buildFilters(p, vault)),
              if (vault.isLoading && !vault.hasLoadedOnce)
                SliverFillRemaining(
                  child: Center(
                    child: CircularProgressIndicator(
                      color: p.accent,
                      strokeWidth: 2.5,
                    ),
                  ),
                )
              else if (vault.displayList.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 100),
                    child: vault.allAnime.isEmpty
                        ? OtakuEmptyState(
                            icon: Icons.bookmarks_outlined,
                            title: 'Your Vault Awaits',
                            subtitle:
                                'Start building your collection from Discover or search any title directly.',
                            actionLabel: 'Add Your First Anime',
                            onAction: _openAddDialog,
                          )
                        : OtakuEmptyState(
                            icon: Icons.filter_alt_off_rounded,
                            title: 'No matching titles',
                            subtitle:
                                'No titles in your Vault match the current status, genre, or search filter.',
                            actionLabel: 'Clear Filters',
                            onAction: () {
                              _searchController.clear();
                              vault.resetFilters();
                            },
                          ),
                  ),
                )
              else if (vault.isGridView)
                _buildGridVault(p, vault)
              else
                _buildListVault(p, vault),
              const SliverToBoxAdapter(child: SizedBox(height: 140)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(OtakuPalette p, VaultProvider vault) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'MY VAULT',
                      style: AppTheme.editorialFont(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: p.textPrimary,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${vault.totalShows} titles · ${vault.totalEpisodes} episodes tracked',
                      style: AppTheme.bodyFont(
                        fontSize: 12,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              // AI Curator button
              OtakuPressable(
                haptic: true,
                onTap: () => _openRecommendations(vault.allAnime),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: p.accent,
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.white,
                        size: 16,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'For You',
                        style: AppTheme.bodyFont(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // View mode toggle
              OtakuPressable(
                haptic: true,
                onTap: vault.toggleViewMode,
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: p.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.border),
                  ),
                  child: Icon(
                    vault.isGridView
                        ? Icons.view_list_rounded
                        : Icons.grid_view_rounded,
                    color: p.textPrimary,
                    size: 19,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              // Sort menu
              PopupMenuButton<VaultSortMode>(
                color: p.cardElevated,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: p.border),
                ),
                onSelected: vault.setSortMode,
                itemBuilder: (_) => [
                  _sortItem(p, VaultSortMode.recent, 'Recently Added',
                      Icons.schedule_rounded, vault.sortMode),
                  _sortItem(p, VaultSortMode.title, 'Title (A–Z)',
                      Icons.sort_by_alpha_rounded, vault.sortMode),
                  _sortItem(p, VaultSortMode.rating, 'Highest Rated',
                      Icons.star_rounded, vault.sortMode),
                  _sortItem(p, VaultSortMode.episodes, 'Most Episodes',
                      Icons.play_circle_outline_rounded, vault.sortMode),
                ],
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: p.card,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.border),
                  ),
                  child: Icon(
                    Icons.sort_rounded,
                    color: p.textPrimary,
                    size: 19,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          // Vault Search Bar
          Container(
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.border),
            ),
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              onChanged: _onSearchChanged,
              style: AppTheme.bodyFont(color: p.textPrimary, fontSize: 14),
              cursorColor: p.accent,
              decoration: InputDecoration(
                hintText: 'Filter your collection...',
                hintStyle: AppTheme.bodyFont(color: p.textMuted, fontSize: 14),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: p.textMuted,
                  size: 20,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          color: p.textSecondary,
                          size: 18,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          vault.setSearchQuery('');
                          setState(() {});
                        },
                      )
                    : null,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  PopupMenuItem<VaultSortMode> _sortItem(
    OtakuPalette p,
    VaultSortMode mode,
    String label,
    IconData icon,
    VaultSortMode current,
  ) {
    final active = mode == current;
    return PopupMenuItem<VaultSortMode>(
      value: mode,
      child: Row(
        children: [
          Icon(icon, size: 18, color: active ? p.accent : p.textSecondary),
          const SizedBox(width: 10),
          Text(
            label,
            style: AppTheme.bodyFont(
              fontSize: 13,
              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
              color: active ? p.accent : p.textPrimary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilters(OtakuPalette p, VaultProvider vault) {
    final statuses = ['All', ...kAnimeStatuses];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: statuses.map((status) {
              final count = vault.countForStatus(status);
              final selected = vault.selectedStatus == status;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    vault.setStatusFilter(status);
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? p.accent : p.card,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: selected ? p.accent : p.border,
                      ),
                    ),
                    child: Text(
                      '$status ($count)',
                      style: AppTheme.bodyFont(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : p.textSecondary,
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        if (vault.availableGenres.length > 2) ...[
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: vault.availableGenres.map((genre) {
                final selected = vault.selectedGenre == genre;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      vault.setGenreFilter(genre);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? p.accentSecondary.withValues(alpha: 0.16)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: selected ? p.accentSecondary : p.border,
                        ),
                      ),
                      child: Text(
                        genre,
                        style: AppTheme.bodyFont(
                          fontSize: 11.5,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? p.accentSecondary : p.textMuted,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildListVault(OtakuPalette p, VaultProvider vault) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final anime = vault.displayList[index];
            final id = anime['id'];
            final heroTag = 'hero_vault_$id';
            return Dismissible(
              key: ValueKey('vault_row_$id'),
              direction: DismissDirection.endToStart,
              confirmDismiss: (_) async {
                await _confirmDelete(anime);
                return false;
              },
              background: Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.only(right: 22),
                alignment: Alignment.centerRight,
                decoration: BoxDecoration(
                  color: p.danger.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: p.danger.withValues(alpha: 0.3)),
                ),
                child: Icon(
                  Icons.delete_outline_rounded,
                  color: p.danger,
                  size: 26,
                ),
              ),
              child: _buildVaultListCard(p, anime, heroTag, vault),
            );
          },
          childCount: vault.displayList.length,
        ),
      ),
    );
  }

  Widget _buildVaultListCard(
    OtakuPalette p,
    Map<String, dynamic> anime,
    String heroTag,
    VaultProvider vault,
  ) {
    final isMovie = (anime['type'] ?? 'TV') == 'Movie';
    final rating = (anime['rating'] as int?) ?? 0;
    final status = (anime['status'] ?? 'Planned').toString();
    final season = (anime['season'] as int?) ?? 1;
    final episode = (anime['episode'] as int?) ?? 1;
    final totalEps = vault.getTotalEpisodes(
      malId: anime['mal_id'],
      title: anime['title']?.toString(),
    );

    double progress;
    if (status == 'Completed') {
      progress = 1.0;
    } else if (totalEps != null && totalEps > 0) {
      progress = (episode / totalEps).clamp(0.05, 1.0);
    } else if (status == 'Planned') {
      progress = 0.08;
    } else {
      progress = (episode / 24).clamp(0.12, 0.92);
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: OtakuPressable(
        onTap: () => _navigateToDetails(
          anime,
          isFromCollection: true,
          heroTag: heroTag,
        ),
        onLongPress: () => _confirmDelete(anime),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: p.border),
          ),
          child: Row(
            children: [
              Hero(
                tag: heroTag,
                child: OtakuPosterImage(
                  imageUrl: anime['poster_url']?.toString(),
                  width: 84,
                  height: 118,
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            (anime['title'] ?? 'Unknown').toString(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.bodyFont(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              height: 1.22,
                            ),
                          ),
                        ),
                        if (rating > 0) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: p.gold.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.star_rounded,
                                    size: 13, color: p.gold),
                                const SizedBox(width: 3),
                                Text(
                                  '$rating',
                                  style: AppTheme.bodyFont(
                                    color: p.gold,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        OtakuStatusPill(status: status, compact: true),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            anime['genre']?.toString() ?? 'Anime',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.bodyFont(
                              color: p.textMuted,
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isMovie
                                    ? 'Feature Film'
                                    : totalEps != null && totalEps > 0
                                        ? 'S$season · Ep $episode / $totalEps'
                                        : 'S$season · Ep $episode',
                                style: AppTheme.bodyFont(
                                  color: p.textSecondary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 6),
                              ClipRRect(
                                borderRadius: BorderRadius.circular(4),
                                child: LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 5,
                                  backgroundColor: p.surface,
                                  valueColor: AlwaysStoppedAnimation(
                                    statusColor(status),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!isMovie) ...[
                          const SizedBox(width: 12),
                          GestureDetector(
                            onTap: () => _quickIncrement(anime),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: p.accent.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: p.accent.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Text(
                                '+1 Ep',
                                style: AppTheme.bodyFont(
                                  color: p.accent,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGridVault(OtakuPalette p, VaultProvider vault) {
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      sliver: SliverGrid(
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          childAspectRatio: 0.62,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
        ),
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final anime = vault.displayList[index];
            final heroTag = 'hero_vault_${anime['id']}';
            final status = (anime['status'] ?? 'Planned').toString();
            final isMovie = (anime['type'] ?? 'TV') == 'Movie';
            final rating = (anime['rating'] as int?) ?? 0;

            return OtakuPressable(
              onTap: () => _navigateToDetails(
                anime,
                isFromCollection: true,
                heroTag: heroTag,
              ),
              onLongPress: () => _confirmDelete(anime),
              child: Container(
                decoration: BoxDecoration(
                  color: p.card,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: p.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Hero(
                            tag: heroTag,
                            child: OtakuPosterImage(
                              imageUrl: anime['poster_url']?.toString(),
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(18),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 8,
                            left: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color: statusColor(status),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    status,
                                    style: AppTheme.bodyFont(
                                      color: Colors.white,
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (rating > 0)
                            Positioned(
                              top: 8,
                              right: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.72),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.star_rounded,
                                        size: 11, color: p.gold),
                                    const SizedBox(width: 2),
                                    Text(
                                      '$rating',
                                      style: AppTheme.bodyFont(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (!isMovie)
                            Positioned(
                              bottom: 8,
                              right: 8,
                              child: GestureDetector(
                                onTap: () => _quickIncrement(anime),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: p.accent,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '+1',
                                    style: AppTheme.bodyFont(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (anime['title'] ?? 'Unknown').toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.bodyFont(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            isMovie
                                ? 'Movie'
                                : 'S${anime['season']} · Ep ${anime['episode']}',
                            style: AppTheme.bodyFont(
                              color: p.textSecondary,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
          childCount: vault.displayList.length,
        ),
      ),
    );
  }
}

class _RecommendationsSheet extends StatefulWidget {
  final List<Map<String, dynamic>> userAnimeList;
  final ValueChanged<Map<String, dynamic>> onOpenDetails;

  const _RecommendationsSheet({
    required this.userAnimeList,
    required this.onOpenDetails,
  });

  @override
  State<_RecommendationsSheet> createState() => _RecommendationsSheetState();
}

class _RecommendationsSheetState extends State<_RecommendationsSheet> {
  List<Map<String, dynamic>> _recommendations = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final recs =
        await RecommendationService.getRecommendations(widget.userAnimeList);
    if (mounted) {
      setState(() {
        _recommendations = recs;
        _loading = false;
      });
    }
  }

  Future<void> _quickAdd(Map<String, dynamic> anime) async {
    HapticFeedback.mediumImpact();
    final vault = context.read<VaultProvider>();
    final added = await vault.addAnime(anime, status: 'Planned');
    if (!mounted) return;
    if (added != null) {
      showOtakuSnack(
        context,
        'Added "${anime['title']}" to Planned',
        icon: Icons.check_circle_rounded,
        iconColor: context.otaku.success,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.otaku;
    final vault = context.watch<VaultProvider>();

    return Container(
      height: MediaQuery.of(context).size.height * 0.84,
      decoration: BoxDecoration(
        color: p.bgElevated,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(
            width: 42,
            height: 4,
            decoration: BoxDecoration(
              color: p.border,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: p.accent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.auto_awesome_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Curated For You',
                        style: AppTheme.displayFont(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                      Text(
                        'Picked from your Vault ratings & favorite genres',
                        style: AppTheme.bodyFont(
                          fontSize: 12,
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _loading
                ? Center(
                    child: CircularProgressIndicator(
                      color: p.accent,
                      strokeWidth: 2.5,
                    ),
                  )
                : _recommendations.isEmpty
                    ? const OtakuEmptyState(
                        icon: Icons.auto_awesome_outlined,
                        title: 'No picks available yet',
                        subtitle:
                            'Add a few shows or try again when connected.',
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                        physics: const BouncingScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          childAspectRatio: 0.61,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                        ),
                        itemCount: _recommendations.length,
                        itemBuilder: (context, index) {
                          final anime = _recommendations[index];
                          final inVault = vault.isInVault(
                            malId: anime['mal_id'],
                            title: anime['title']?.toString(),
                          );
                          final score =
                              (anime['score'] as num?)?.toDouble() ?? 0.0;

                          return OtakuPressable(
                            onTap: () => widget.onOpenDetails(anime),
                            child: Container(
                              decoration: BoxDecoration(
                                color: p.card,
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: p.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        OtakuPosterImage(
                                          imageUrl:
                                              anime['poster_url']?.toString(),
                                          borderRadius:
                                              const BorderRadius.vertical(
                                            top: Radius.circular(18),
                                          ),
                                        ),
                                        if (score > 0)
                                          Positioned(
                                            top: 8,
                                            right: 8,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 3,
                                              ),
                                              decoration: BoxDecoration(
                                                color: Colors.black
                                                    .withValues(alpha: 0.72),
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                              child: Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons.star_rounded,
                                                    size: 11,
                                                    color: p.gold,
                                                  ),
                                                  const SizedBox(width: 3),
                                                  Text(
                                                    score.toStringAsFixed(1),
                                                    style: AppTheme.bodyFont(
                                                      color: Colors.white,
                                                      fontSize: 10.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        Positioned(
                                          bottom: 8,
                                          right: 8,
                                          child: GestureDetector(
                                            onTap: inVault
                                                ? null
                                                : () => _quickAdd(anime),
                                            child: Container(
                                              padding: const EdgeInsets.all(7),
                                              decoration: BoxDecoration(
                                                color: inVault
                                                    ? p.success
                                                    : p.accent,
                                                shape: BoxShape.circle,
                                              ),
                                              child: Icon(
                                                inVault
                                                    ? Icons.check_rounded
                                                    : Icons.add_rounded,
                                                size: 15,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Padding(
                                    padding: const EdgeInsets.all(10),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          (anime['title'] ?? 'Unknown')
                                              .toString(),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTheme.bodyFont(
                                            color: p.textPrimary,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12.5,
                                            height: 1.2,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          anime['seed_title']?.toString() ??
                                              'Recommended',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTheme.bodyFont(
                                            color: p.accentSecondary,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ).animate().fadeIn(
                              delay: Duration(milliseconds: 40 * index));
                        },
                      ),
          ),
        ],
      ),
    );
  }
}

class _AddAnimeSheet extends StatefulWidget {
  final ValueChanged<Map<String, dynamic>> onOpenDetails;

  const _AddAnimeSheet({required this.onOpenDetails});

  @override
  State<_AddAnimeSheet> createState() => _AddAnimeSheetState();
}

class _AddAnimeSheetState extends State<_AddAnimeSheet> {
  final _controller = TextEditingController();
  List<Map<String, dynamic>> _searchResults = [];
  bool _isSearching = false;
  Timer? _debounce;
  int _epoch = 0;

  @override
  void dispose() {
    _controller.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    if (query.trim().isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }

    setState(() => _isSearching = true);
    final currentEpoch = ++_epoch;
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      final results =
          await AnimeRepository.instance.searchAnime(query, limit: 15);
      if (mounted && currentEpoch == _epoch) {
        setState(() {
          _searchResults = results;
          _isSearching = false;
        });
      }
    });
  }

  Map<String, dynamic> _mapApiItem(Map<String, dynamic> raw) {
    return {
      'mal_id': raw['mal_id'],
      'anilist_id': raw['anilist_id'],
      'title': raw['title_english'] ?? raw['title'],
      'poster_url': raw['images']?['jpg']?['large_image_url'] ?? '',
      'type': raw['type'] ?? 'TV',
      'genre': (raw['genres'] is List && (raw['genres'] as List).isNotEmpty)
          ? raw['genres'][0]['name']
          : 'Anime',
      'genres': raw['genres'],
      'score': raw['score'],
      'episodes': raw['episodes'],
      'status': 'Planned',
      'synopsis': raw['synopsis'],
    };
  }

  Future<void> _instantAdd(Map<String, dynamic> raw) async {
    HapticFeedback.mediumImpact();
    final mapped = _mapApiItem(raw);
    final added =
        await context.read<VaultProvider>().addAnime(mapped, status: 'Planned');
    if (!mounted) return;
    if (added != null) {
      showOtakuSnack(
        context,
        'Added "${mapped['title']}" to Planned',
        icon: Icons.check_circle_rounded,
        iconColor: context.otaku.success,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.otaku;
    final vault = context.watch<VaultProvider>();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: BoxDecoration(
          color: p.bgElevated,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          border: Border(top: BorderSide(color: p.border)),
        ),
        child: Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: p.border,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Add to Vault',
              style: AppTheme.displayFont(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: p.textPrimary,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
              child: TextField(
                controller: _controller,
                onChanged: _onSearchChanged,
                autofocus: true,
                style: AppTheme.bodyFont(color: p.textPrimary, fontSize: 14),
                cursorColor: p.accent,
                decoration: InputDecoration(
                  hintText: 'Type an anime title...',
                  prefixIcon: Icon(Icons.search_rounded, color: p.textMuted),
                  suffixIcon: _controller.text.isNotEmpty
                      ? IconButton(
                          icon: Icon(Icons.close_rounded, color: p.textMuted),
                          onPressed: () {
                            _controller.clear();
                            _onSearchChanged('');
                          },
                        )
                      : null,
                ),
              ),
            ),
            Expanded(
              child: _isSearching
                  ? Center(
                      child: CircularProgressIndicator(
                        color: p.accent,
                        strokeWidth: 2.5,
                      ),
                    )
                  : _searchResults.isEmpty
                      ? OtakuEmptyState(
                          icon: Icons.search_rounded,
                          title: _controller.text.isEmpty
                              ? 'Search Anime'
                              : 'No Results Found',
                          subtitle: _controller.text.isEmpty
                              ? 'Find any series or movie to add straight into your Vault.'
                              : 'Try another title or spelling.',
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                          physics: const BouncingScrollPhysics(),
                          itemCount: _searchResults.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final raw = _searchResults[index];
                            final title =
                                (raw['title_english'] ?? raw['title'] ?? '')
                                    .toString();
                            final inVault = vault.isInVault(
                              malId: raw['mal_id'],
                              title: title,
                            );
                            final score = raw['score'];

                            return OtakuPressable(
                              onTap: () {
                                Navigator.pop(context);
                                widget.onOpenDetails(_mapApiItem(raw));
                              },
                              child: Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: p.card,
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: p.border),
                                ),
                                child: Row(
                                  children: [
                                    OtakuPosterImage(
                                      imageUrl: raw['images']?['jpg']
                                              ?['image_url']
                                          ?.toString(),
                                      width: 52,
                                      height: 74,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            title,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTheme.bodyFont(
                                              fontWeight: FontWeight.w700,
                                              color: p.textPrimary,
                                              fontSize: 13.5,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              Text(
                                                '${raw['type'] ?? 'TV'}${raw['episodes'] != null ? ' · ${raw['episodes']} eps' : ''}',
                                                style: AppTheme.bodyFont(
                                                  color: p.textSecondary,
                                                  fontSize: 11.5,
                                                ),
                                              ),
                                              if (score != null) ...[
                                                const SizedBox(width: 8),
                                                Icon(Icons.star_rounded,
                                                    size: 13, color: p.gold),
                                                const SizedBox(width: 2),
                                                Text(
                                                  '$score',
                                                  style: AppTheme.bodyFont(
                                                    color: p.textPrimary,
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    IconButton(
                                      onPressed: inVault
                                          ? null
                                          : () => _instantAdd(raw),
                                      icon: Icon(
                                        inVault
                                            ? Icons.check_circle_rounded
                                            : Icons.add_circle_rounded,
                                        color: inVault ? p.success : p.accent,
                                        size: 28,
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
        ),
      ),
    );
  }
}
