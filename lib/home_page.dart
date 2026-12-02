import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

import 'anime_details_page.dart';
import 'constants.dart';
import 'native_ad_widget.dart';
import 'providers/home_provider.dart';
import 'providers/vault_provider.dart';
import 'services/theme_provider.dart';
import 'theme/app_theme.dart';
import 'widgets/otaku_widgets.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with AutomaticKeepAliveClientMixin {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  final PageController _heroPageController =
      PageController(viewportFraction: 0.88);

  int _currentHeroIndex = 0;
  Timer? _debounce;
  Timer? _heroTimer;

  static const List<String> _searchTypes = ['All', 'TV', 'Movie', 'OVA'];

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(() {
      if (_searchFocusNode.hasFocus) _searchFocusNode.unfocus();
    });
    _startHeroTimer();
  }

  void _startHeroTimer() {
    _heroTimer?.cancel();
    _heroTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      if (!mounted) return;
      final trending = context.read<HomeProvider>().trending;
      if (trending.isNotEmpty && _heroPageController.hasClients) {
        final count = min(6, trending.length);
        final next = (_currentHeroIndex + 1) % count;
        _heroPageController.animateToPage(
          next,
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    _scrollController.dispose();
    _heroPageController.dispose();
    _debounce?.cancel();
    _heroTimer?.cancel();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    final provider = context.read<HomeProvider>();
    if (query.trim().isEmpty) {
      provider.clearSearch();
      setState(() {});
      return;
    }
    setState(() {});
    _debounce = Timer(const Duration(milliseconds: 420), () {
      if (mounted) provider.searchAnime(query);
    });
  }

  void _clearSearch() {
    _debounce?.cancel();
    _searchController.clear();
    _searchFocusNode.unfocus();
    context.read<HomeProvider>().clearSearch();
    setState(() {});
  }

  Future<void> _quickAddToVault(Map<String, dynamic> item) async {
    HapticFeedback.mediumImpact();
    final vault = context.read<VaultProvider>();
    final title = (item['title_english'] ?? item['title'] ?? 'Anime').toString();

    if (vault.isInVault(malId: item['mal_id'], title: title)) {
      showOtakuSnack(
        context,
        '$title is already in your Vault',
        icon: Icons.bookmark_added_rounded,
        iconColor: context.otaku.success,
      );
      return;
    }

    final added = await vault.addAnime(item, status: 'Planned');
    if (!mounted) return;
    if (added != null) {
      showOtakuSnack(
        context,
        'Added "$title" to Planned',
        icon: Icons.check_circle_rounded,
        iconColor: context.otaku.success,
      );
    } else {
      showOtakuSnack(
        context,
        'Could not add "$title" right now',
        icon: Icons.error_outline_rounded,
        iconColor: context.otaku.danger,
      );
    }
  }

  void _navToDetails(Map<String, dynamic> apiData, String heroTag) {
    FocusScope.of(context).unfocus();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => AnimeDetailsPage(
          heroTag: heroTag,
          anime: {
            'mal_id': apiData['mal_id'],
            'anilist_id': apiData['anilist_id'],
            'title': apiData['title_english'] ?? apiData['title'],
            'poster_url': apiData['images']?['jpg']?['large_image_url'] ??
                apiData['poster_url'] ??
                '',
            'type': apiData['type'] ?? 'TV',
            'genre': (apiData['genres'] is List &&
                    (apiData['genres'] as List).isNotEmpty)
                ? apiData['genres'][0]['name']
                : (apiData['genre'] ?? 'Anime'),
            'genres': apiData['genres'],
            'score': apiData['score'],
            'episodes': apiData['episodes'],
            'status': apiData['status'],
            'synopsis': apiData['synopsis'],
          },
          isFromCollection: false,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final p = context.otaku;
    final home = context.watch<HomeProvider>();
    final vault = context.watch<VaultProvider>();
    final themeProvider = context.watch<ThemeProvider>();

    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: p.accent,
          backgroundColor: p.card,
          onRefresh: () => home.fetchHomeData(forceRefresh: true),
          child: GestureDetector(
            onTap: () {
              if (_searchFocusNode.hasFocus) _searchFocusNode.unfocus();
            },
            child: CustomScrollView(
              controller: _scrollController,
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                // ── TOP BAR ──
                SliverToBoxAdapter(
                  child: _buildHeader(p, themeProvider, vault),
                ),

                // ── SEARCH BAR ──
                SliverToBoxAdapter(
                  child: _buildSearchBar(p, home),
                ),

                if (home.isSearching)
                  ..._buildSearchSlivers(p, home, vault)
                else if (home.isLoading && home.trending.isEmpty)
                  const SliverToBoxAdapter(child: _HomeSkeleton())
                else if (home.trending.isEmpty &&
                    home.seasonal.isEmpty &&
                    home.upcoming.isEmpty &&
                    home.topRated.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 100),
                      child: OtakuEmptyState(
                        icon: Icons.wifi_off_rounded,
                        title: 'Could not load Discover',
                        subtitle:
                            'Check your internet connection and tap retry to fetch seasonal & trending anime.',
                        actionLabel: 'Retry',
                        onAction: () => home.fetchHomeData(forceRefresh: true),
                      ),
                    ),
                  )
                else ...[
                        // ── GENRE EXPLORER CHIPS ──
                        SliverToBoxAdapter(
                          child: _buildGenreBar(p, home),
                        ),

                        if (home.selectedGenreId != null)
                          _buildGenreResults(p, home, vault)
                        else ...[
                          // ── HERO SPOTLIGHT CAROUSEL ──
                          if (home.trending.isNotEmpty)
                            SliverToBoxAdapter(
                              child: _buildHeroCarousel(p, home.trending, vault),
                            ),

                          // ── AIRING NOW ──
                          SliverToBoxAdapter(
                            child: _buildHorizontalSection(
                              p: p,
                              title: 'Top Airing',
                              subtitle: 'Hottest ongoing series right now',
                              icon: Icons.local_fire_department_rounded,
                              data: home.trending,
                              sectionKey: 'airing',
                              vault: vault,
                            ),
                          ),

                          // ── THIS SEASON ──
                          if (home.seasonal.isNotEmpty)
                            SliverToBoxAdapter(
                              child: _buildHorizontalSection(
                                p: p,
                                title: 'This Season',
                                subtitle: 'Current broadcast lineup',
                                icon: Icons.live_tv_rounded,
                                data: home.seasonal,
                                sectionKey: 'seasonal',
                                vault: vault,
                              ),
                            ),

                          // ── NATIVE AD (COLLAPSES IF OFFLINE/FAIL/PREMIUM) ──
                          const SliverToBoxAdapter(
                            child: NativeAdWidget(
                              templateType: TemplateType.small,
                            ),
                          ),

                          // ── COMING SOON ──
                          if (home.upcoming.isNotEmpty)
                            SliverToBoxAdapter(
                              child: _buildHorizontalSection(
                                p: p,
                                title: 'Coming Soon',
                                subtitle: 'Most anticipated upcoming premieres',
                                icon: Icons.upcoming_rounded,
                                data: home.upcoming,
                                sectionKey: 'upcoming',
                                vault: vault,
                              ),
                            ),

                          // ── HALL OF FAME ──
                          if (home.topRated.isNotEmpty)
                            SliverToBoxAdapter(
                              child: _buildHorizontalSection(
                                p: p,
                                title: 'Hall of Fame',
                                subtitle: 'Highest rated anime of all time',
                                icon: Icons.workspace_premium_rounded,
                                data: home.topRated,
                                sectionKey: 'top',
                                vault: vault,
                              ),
                            ),
                        ],
                      ],

                      const SliverToBoxAdapter(child: SizedBox(height: 112)),
                    ],
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    OtakuPalette p,
    ThemeProvider themeProvider,
    VaultProvider vault,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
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
                  'DISCOVER',
                  style: AppTheme.editorialFont(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: p.textPrimary,
                    letterSpacing: 2.2,
                  ),
                ),
                Text(
                  'Curated seasonal & classic anime',
                  style: AppTheme.bodyFont(
                    fontSize: 11.5,
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          OtakuPressable(
            haptic: true,
            onTap: themeProvider.toggleTheme,
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: p.card,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: p.border),
              ),
              child: Icon(
                themeProvider.isDarkMode
                    ? Icons.light_mode_rounded
                    : Icons.dark_mode_rounded,
                color: p.textPrimary,
                size: 19,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar(OtakuPalette p, HomeProvider home) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
          child: Container(
            decoration: BoxDecoration(
              color: p.card,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _searchFocusNode.hasFocus ? p.accent : p.border,
                width: 1.2,
              ),
            ),
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              onChanged: _onSearchChanged,
              style: AppTheme.bodyFont(color: p.textPrimary, fontSize: 14),
              cursorColor: p.accent,
              decoration: InputDecoration(
                hintText: 'Search titles, studios, or genres...',
                hintStyle: AppTheme.bodyFont(color: p.textMuted, fontSize: 14),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: p.textMuted,
                  size: 21,
                ),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          color: p.textSecondary,
                          size: 20,
                        ),
                        onPressed: _clearSearch,
                      )
                    : null,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 15,
                ),
              ),
            ),
          ),
        ),
        if (home.isSearching)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Row(
              children: _searchTypes.map((type) {
                final selected = home.searchTypeFilter == type;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      home.setSearchTypeFilter(type);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: selected ? p.accent : p.card,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: selected ? p.accent : p.border,
                        ),
                      ),
                      child: Text(
                        type,
                        style: AppTheme.bodyFont(
                          fontSize: 12,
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
      ],
    );
  }

  Widget _buildGenreBar(OtakuPalette p, HomeProvider home) {
    return SizedBox(
      height: 40,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: kDiscoverGenres.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final option = kDiscoverGenres[index];
          final selected = home.selectedGenreId == option.genreId;
          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              home.selectGenre(option.genreId, option.label);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: selected ? p.accent : p.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected ? p.accent : p.border,
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                option.label,
                style: AppTheme.bodyFont(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : p.textSecondary,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeroCarousel(
    OtakuPalette p,
    List<Map<String, dynamic>> trending,
    VaultProvider vault,
  ) {
    final int itemCount = min(6, trending.length);
    return Column(
      children: [
        const SizedBox(height: 18),
        SizedBox(
          height: 360,
          child: PageView.builder(
            controller: _heroPageController,
            physics: const BouncingScrollPhysics(),
            onPageChanged: (index) =>
                setState(() => _currentHeroIndex = index),
            itemCount: itemCount,
            itemBuilder: (context, index) {
              return AnimatedBuilder(
                animation: _heroPageController,
                builder: (context, child) {
                  double scale = 1.0;
                  if (_heroPageController.position.haveDimensions) {
                    final delta = (_heroPageController.page ?? 0) - index;
                    scale = (1 - delta.abs() * 0.08).clamp(0.9, 1.0);
                  }
                  return Transform.scale(scale: scale, child: child);
                },
                child: _buildHeroCard(p, trending[index], index, vault),
              );
            },
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(itemCount, (index) {
            final active = index == _currentHeroIndex;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              height: 4,
              width: active ? 26 : 6,
              decoration: BoxDecoration(
                color: active ? p.accent : p.border,
                borderRadius: BorderRadius.circular(4),
              ),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildHeroCard(
    OtakuPalette p,
    Map<String, dynamic> item,
    int index,
    VaultProvider vault,
  ) {
    final title = (item['title_english'] ?? item['title'] ?? 'Unknown').toString();
    final id = item['mal_id'] ?? index;
    final heroTag = 'hero_spotlight_${index}_$id';
    final posterUrl =
        item['images']?['jpg']?['large_image_url']?.toString() ?? '';
    final inVault = vault.isInVault(malId: item['mal_id'], title: title);
    final genres = (item['genres'] as List?)
            ?.take(2)
            .map((g) => g['name'].toString())
            .toList() ??
        [];

    return OtakuPressable(
      onTap: () => _navToDetails(item, heroTag),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.28),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Hero(
                tag: heroTag,
                child: OtakuPosterImage(
                  imageUrl: posterUrl,
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                ),
              ),
              // Top badges
              Positioned(
                top: 14,
                left: 14,
                right: 14,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: p.accent,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.local_fire_department_rounded,
                            color: Colors.white,
                            size: 13,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '#${index + 1} TRENDING',
                            style: AppTheme.bodyFont(
                              color: Colors.white,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (item['score'] != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.18),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.star_rounded, color: p.gold, size: 14),
                            const SizedBox(width: 4),
                            Text(
                              '${item['score']}',
                              style: AppTheme.bodyFont(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              // Bottom metadata + quick add CTA on solid translucent dark band
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
                  color: Colors.black.withValues(alpha: 0.78),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (genres.isNotEmpty)
                        Wrap(
                          spacing: 6,
                          children: genres
                              .map(
                                (g) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    g,
                                    style: AppTheme.bodyFont(
                                      color: Colors.white,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      const SizedBox(height: 8),
                      Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.displayFont(
                          color: Colors.white,
                          fontSize: 21,
                          fontWeight: FontWeight.w900,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          if (item['type'] != null)
                            Text(
                              '${item['type']}',
                              style: AppTheme.bodyFont(
                                color: Colors.white70,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          if (item['episodes'] != null) ...[
                            Text(
                              '  ·  ${item['episodes']} eps',
                              style: AppTheme.bodyFont(
                                color: Colors.white70,
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                          const Spacer(),
                          GestureDetector(
                            onTap: () => _quickAddToVault(item),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 7,
                              ),
                              decoration: BoxDecoration(
                                color: inVault
                                    ? p.success
                                    : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    inVault
                                        ? Icons.check_rounded
                                        : Icons.bookmark_add_rounded,
                                    size: 14,
                                    color: inVault ? Colors.white : Colors.black,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    inVault ? 'In Vault' : '+ Vault',
                                    style: AppTheme.bodyFont(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color: inVault ? Colors.white : Colors.black,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHorizontalSection({
    required OtakuPalette p,
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Map<String, dynamic>> data,
    required String sectionKey,
    required VaultProvider vault,
  }) {
    if (data.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        OtakuSectionHeader(
          title: title,
          subtitle: subtitle,
          icon: icon,
        ),
        SizedBox(
          height: 248,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: data.length,
            itemBuilder: (context, index) {
              final item = data[index];
              final animeTitle =
                  (item['title_english'] ?? item['title'] ?? 'Unknown')
                      .toString();
              final id = item['mal_id'] ?? index;
              final heroTag = 'hero_${sectionKey}_${index}_$id';
              final score = item['score'];
              final posterUrl =
                  item['images']?['jpg']?['large_image_url']?.toString() ?? '';
              final inVault =
                  vault.isInVault(malId: item['mal_id'], title: animeTitle);

              return Padding(
                padding: const EdgeInsets.only(right: 14),
                child: OtakuPressable(
                  onTap: () => _navToDetails(item, heroTag),
                  child: SizedBox(
                    width: 136,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Container(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: p.border),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  Hero(
                                    tag: heroTag,
                                    child: OtakuPosterImage(
                                      imageUrl: posterUrl,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                  if (score != null)
                                    Positioned(
                                      top: 8,
                                      right: 8,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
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
                                              (score as num).toStringAsFixed(1),
                                              style: AppTheme.bodyFont(
                                                color: Colors.white,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  if (inVault)
                                    Positioned(
                                      top: 8,
                                      left: 8,
                                      child: Container(
                                        padding: const EdgeInsets.all(5),
                                        decoration: BoxDecoration(
                                          color: p.success,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.check_rounded,
                                          size: 11,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 9),
                        Text(
                          animeTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.bodyFont(
                            color: p.textPrimary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item['type']?.toString() ?? 'TV',
                          style: AppTheme.bodyFont(
                            color: p.textMuted,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildGenreResults(
    OtakuPalette p,
    HomeProvider home,
    VaultProvider vault,
  ) {
    if (home.isGenreLoading) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 64),
          child: Center(
            child: CircularProgressIndicator(color: p.accent, strokeWidth: 2.5),
          ),
        ),
      );
    }

    if (home.genreAnime.isEmpty) {
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: OtakuEmptyState(
            icon: Icons.filter_list_off_rounded,
            title: 'No ${home.selectedGenreLabel} titles loaded',
            subtitle: 'Check your connection or try another genre.',
            actionLabel: 'Back to All',
            onAction: () => home.selectGenre(null, 'All'),
          ),
        ),
      );
    }

    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      sliver: SliverMasonryGrid.count(
        crossAxisCount: 2,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childCount: home.genreAnime.length,
        itemBuilder: (context, index) => _buildGridAnimeCard(
          p,
          home.genreAnime[index],
          'hero_genre_${index}_${home.genreAnime[index]['mal_id'] ?? index}',
          vault,
        ),
      ),
    );
  }

  List<Widget> _buildSearchSlivers(
    OtakuPalette p,
    HomeProvider home,
    VaultProvider vault,
  ) {
    if (home.isSearchLoading) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 72),
            child: Column(
              children: [
                CircularProgressIndicator(color: p.accent, strokeWidth: 2.5),
                const SizedBox(height: 16),
                Text(
                  'Searching anime database...',
                  style: AppTheme.bodyFont(
                    color: p.textSecondary,
                    fontSize: 13.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ];
    }

    if (home.searchResults.isEmpty) {
      return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: OtakuEmptyState(
              icon: Icons.search_off_rounded,
              title: 'No matches for "${home.searchQuery}"',
              subtitle: 'Try a different title, Japanese romanji, or clear the format filter.',
            ),
          ),
        ),
      ];
    }

    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
        sliver: SliverMasonryGrid.count(
          crossAxisCount: 2,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
          childCount: home.searchResults.length,
          itemBuilder: (context, index) => _buildGridAnimeCard(
            p,
            home.searchResults[index],
            'hero_search_${index}_${home.searchResults[index]['mal_id'] ?? index}',
            vault,
          ),
        ),
      ),
    ];
  }

  Widget _buildGridAnimeCard(
    OtakuPalette p,
    Map<String, dynamic> item,
    String heroTag,
    VaultProvider vault,
  ) {
    final title =
        (item['title_english'] ?? item['title'] ?? 'Unknown').toString();
    final score = item['score'];
    final posterUrl =
        item['images']?['jpg']?['large_image_url']?.toString() ?? '';
    final inVault = vault.isInVault(malId: item['mal_id'], title: title);

    return OtakuPressable(
      onTap: () => _navToDetails(item, heroTag),
      child: Container(
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(18),
              ),
              child: AspectRatio(
                aspectRatio: 2 / 3,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Hero(
                      tag: heroTag,
                      child: OtakuPosterImage(
                        imageUrl: posterUrl,
                        fit: BoxFit.cover,
                      ),
                    ),
                    if (score != null)
                      Positioned(
                        top: 8,
                        right: 8,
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
                              Icon(Icons.star_rounded, size: 11, color: p.gold),
                              const SizedBox(width: 3),
                              Text(
                                (score as num).toStringAsFixed(1),
                                style: AppTheme.bodyFont(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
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
                        onTap: () => _quickAddToVault(item),
                        child: Container(
                          padding: const EdgeInsets.all(7),
                          decoration: BoxDecoration(
                            color: inVault
                                ? p.success
                                : Colors.black.withValues(alpha: 0.72),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Icon(
                            inVault
                                ? Icons.check_rounded
                                : Icons.bookmark_add_outlined,
                            size: 15,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.bodyFont(
                      color: p.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${item['type'] ?? 'TV'}${item['episodes'] != null ? ' · ${item['episodes']} eps' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.bodyFont(
                      color: p.textSecondary,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeSkeleton extends StatelessWidget {
  const _HomeSkeleton();

  @override
  Widget build(BuildContext context) {
    final p = context.otaku;
    return Shimmer.fromColors(
      baseColor: p.card,
      highlightColor: p.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _box(64, 34, 20),
                const SizedBox(width: 8),
                _box(84, 34, 20),
                const SizedBox(width: 8),
                _box(92, 34, 20),
              ],
            ),
            const SizedBox(height: 20),
            _box(double.infinity, 340, 26),
            const SizedBox(height: 28),
            _box(150, 20, 6),
            const SizedBox(height: 14),
            SizedBox(
              height: 210,
              child: Row(
                children: [
                  Expanded(child: _box(double.infinity, 210, 18)),
                  const SizedBox(width: 14),
                  Expanded(child: _box(double.infinity, 210, 18)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _box(double w, double h, double r) {
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(r),
      ),
    );
  }
}
