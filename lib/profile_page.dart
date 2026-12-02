import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'anime_details_page.dart';
import 'constants.dart';
import 'legal_data.dart';
import 'legal_page.dart';
import 'providers/vault_provider.dart';
import 'services/arcade_stats_service.dart';
import 'services/theme_provider.dart';
import 'theme/app_theme.dart';
import 'widgets/otaku_widgets.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  ArcadeStats? _arcadeStats;
  String _appVersion = '';
  int _touchedGenreIndex = -1;

  @override
  void initState() {
    super.initState();
    _loadExtras();
    ArcadeStatsService.revision.addListener(_loadExtras);
  }

  @override
  void dispose() {
    ArcadeStatsService.revision.removeListener(_loadExtras);
    super.dispose();
  }

  Future<void> _loadExtras() async {
    final stats = await ArcadeStatsService.load();
    String ver = '';
    try {
      final info = await PackageInfo.fromPlatform();
      ver = 'v${info.version} (${info.buildNumber})';
    } catch (_) {}
    if (mounted) {
      setState(() {
        _arcadeStats = stats;
        _appVersion = ver;
      });
    }
  }

  String _rankForLevel(int level) {
    if (level >= 75) return 'Sovereign';
    if (level >= 50) return 'Legend';
    if (level >= 35) return 'Hashira';
    if (level >= 20) return 'Veteran';
    if (level >= 10) return 'Otaku';
    if (level >= 5) return 'Fan';
    return 'Initiate';
  }

  String _formatWatchTime(int totalMinutes) {
    final days = totalMinutes ~/ 1440;
    final hours = (totalMinutes % 1440) ~/ 60;
    final mins = totalMinutes % 60;
    if (days > 0) return '${days}d ${hours}h';
    if (hours > 0) return '${hours}h ${mins}m';
    return '${mins}m';
  }

  Future<void> _confirmSignOut() async {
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
          'Sign Out?',
          style: AppTheme.displayFont(
            color: p.textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: Text(
          'Your Vault remains safely synced in the cloud.',
          style: AppTheme.bodyFont(color: p.textSecondary, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              'Stay',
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
              'Sign Out',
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
    context.read<VaultProvider>().clearOnSignOut();
    await Supabase.instance.client.auth.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.otaku;
    final vault = context.watch<VaultProvider>();
    final themeProvider = context.watch<ThemeProvider>();
    User? user;
    try {
      user = Supabase.instance.client.auth.currentUser;
    } catch (_) {}

    final displayName = (user?.userMetadata?['full_name'] ??
            user?.email?.split('@').first ??
            'Otaku')
        .toString();

    final totalEps = vault.totalEpisodes;
    final level = (totalEps ~/ 100) + 1;
    final levelProgress = (totalEps % 100) / 100.0;
    final rankTitle = _rankForLevel(level);

    final genreMap = vault.genreBreakdown;
    final sortedGenres = genreMap.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final topGenres = sortedGenres.take(5).toList();
    final totalTopGenreCount =
        topGenres.fold<int>(0, (sum, e) => sum + e.value);

    final recent = vault.allAnime.take(5).toList();

    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: p.accent,
          backgroundColor: p.card,
          onRefresh: () async {
            await Future.wait([
              vault.fetchVault(),
              _loadExtras(),
            ]);
          },
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 120),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Bar
                Row(
                  children: [
                    Text(
                      'PROFILE',
                      style: AppTheme.editorialFont(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        color: p.textPrimary,
                        letterSpacing: 2,
                      ),
                    ),
                    const Spacer(),
                    OtakuPressable(
                      haptic: true,
                      onTap: _confirmSignOut,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: p.card,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: p.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.logout_rounded,
                                size: 16, color: p.danger),
                            const SizedBox(width: 6),
                            Text(
                              'Sign Out',
                              style: AppTheme.bodyFont(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: p.danger,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                // ── OTAKU PASSPORT CARD ──
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: p.card,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: p.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: p.accent,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              displayName.isNotEmpty
                                  ? displayName[0].toUpperCase()
                                  : 'O',
                              style: AppTheme.editorialFont(
                                color: Colors.white,
                                fontSize: 28,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.displayFont(
                                    color: p.textPrimary,
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: p.accent,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        'LV $level · $rankTitle',
                                        style: AppTheme.bodyFont(
                                          color: Colors.white,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    if (_arcadeStats != null)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: p.cardElevated,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          border: Border.all(color: p.border),
                                        ),
                                        child: Text(
                                          'Arcade: ${_arcadeStats!.totalXp} XP',
                                          style: AppTheme.bodyFont(
                                            color: p.textSecondary,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              'NEXT RANK PROGRESS',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.bodyFont(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: p.textSecondary,
                                letterSpacing: 0.8,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${totalEps % 100} / 100 eps',
                            style: AppTheme.bodyFont(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: levelProgress,
                          minHeight: 8,
                          backgroundColor: p.surface,
                          valueColor: AlwaysStoppedAnimation(p.accent),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                // ── KPI GRID ──
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.28,
                  children: [
                    _statCard(
                      p,
                      'Episodes',
                      '$totalEps',
                      Icons.play_circle_outline_rounded,
                      p.accent,
                    ),
                    _statCard(
                      p,
                      'Watch Time',
                      _formatWatchTime(vault.totalMinutes),
                      Icons.schedule_rounded,
                      p.accent,
                    ),
                    _statCard(
                      p,
                      'Collection',
                      '${vault.totalShows} shows',
                      Icons.bookmarks_outlined,
                      p.info,
                    ),
                    _statCard(
                      p,
                      'Avg Rating',
                      vault.averageRating > 0
                          ? '${vault.averageRating.toStringAsFixed(1)} ★'
                          : 'No ratings',
                      Icons.star_outline_rounded,
                      p.gold,
                    ),
                  ],
                ),

                // ── COLLECTION STATUS BREAKDOWN ──
                if (vault.totalShows > 0) ...[
                  const SizedBox(height: 22),
                  _buildStatusBreakdown(p, vault),
                ],

                // ── GENRE AFFINITY DONUT ──
                if (topGenres.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  _buildGenreBreakdown(p, topGenres, totalTopGenreCount),
                ],

                // ── RECENTLY IN VAULT ──
                if (recent.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  Text(
                    'Recently Added',
                    style: AppTheme.displayFont(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 158,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: recent.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 12),
                      itemBuilder: (context, i) {
                        final item = recent[i];
                        final heroTag = 'hero_profile_recent_${item['id']}';
                        return OtakuPressable(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => AnimeDetailsPage(
                                  anime: item,
                                  isFromCollection: true,
                                  heroTag: heroTag,
                                ),
                              ),
                            );
                          },
                          child: SizedBox(
                            width: 96,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Hero(
                                    tag: heroTag,
                                    child: OtakuPosterImage(
                                      imageUrl: item['poster_url']?.toString(),
                                      width: 96,
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  (item['title'] ?? '').toString(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.bodyFont(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: p.textPrimary,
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

                const SizedBox(height: 24),

                // ── PREFERENCES & LEGAL ──
                Material(
                  color: p.card,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                    side: BorderSide(color: p.border),
                  ),
                  child: Column(
                    children: [
                      SwitchListTile.adaptive(
                        value: themeProvider.isDarkMode,
                        activeTrackColor: p.accent,
                        onChanged: (val) {
                          HapticFeedback.selectionClick();
                          themeProvider.setDarkMode(val);
                        },
                        secondary: Icon(
                          themeProvider.isDarkMode
                              ? Icons.dark_mode_rounded
                              : Icons.light_mode_rounded,
                          color: p.accent,
                        ),
                        title: Text(
                          'Obsidian Dark Theme',
                          style: AppTheme.bodyFont(
                            color: p.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                        subtitle: Text(
                          themeProvider.isDarkMode
                              ? 'Switch to Washi Light Mode'
                              : 'Switch to Obsidian Dark Mode',
                          style: AppTheme.bodyFont(
                            color: p.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Divider(color: p.border, height: 1),
                      ListTile(
                        leading: Icon(Icons.privacy_tip_outlined,
                            color: p.textSecondary),
                        title: Text(
                          'Privacy Policy',
                          style: AppTheme.bodyFont(
                            color: p.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        trailing: Icon(Icons.chevron_right_rounded,
                            color: p.textMuted),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const LegalPage(
                              title: 'Privacy Policy',
                              content: privacyPolicyText,
                            ),
                          ),
                        ),
                      ),
                      Divider(color: p.border, height: 1),
                      ListTile(
                        leading:
                            Icon(Icons.article_outlined, color: p.textSecondary),
                        title: Text(
                          'Terms & Conditions',
                          style: AppTheme.bodyFont(
                            color: p.textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        trailing: Icon(Icons.chevron_right_rounded,
                            color: p.textMuted),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const LegalPage(
                              title: 'Terms & Conditions',
                              content: termsConditionsText,
                            ),
                          ),
                        ),
                      ),
                      if (_appVersion.isNotEmpty) ...[
                        Divider(color: p.border, height: 1),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'OtakuRealm',
                                style: AppTheme.bodyFont(
                                  color: p.textMuted,
                                  fontSize: 12,
                                ),
                              ),
                              Text(
                                _appVersion,
                                style: AppTheme.bodyFont(
                                  color: p.textMuted,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statCard(
    OtakuPalette p,
    String title,
    String value,
    IconData icon,
    Color tint,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: tint, size: 18),
          ),
          const Spacer(),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.displayFont(
              fontSize: 18.5,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          Text(
            title,
            style: AppTheme.bodyFont(
              fontSize: 11.5,
              color: p.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBreakdown(OtakuPalette p, VaultProvider vault) {
    final total = vault.totalShows;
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
            'Vault Breakdown',
            style: AppTheme.displayFont(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 10,
              child: Row(
                children: kAnimeStatuses.map((status) {
                  final count = vault.countForStatus(status);
                  if (count == 0) return const SizedBox.shrink();
                  return Expanded(
                    flex: count,
                    child: Container(color: statusColor(status)),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            children: kAnimeStatuses.map((status) {
              final count = vault.countForStatus(status);
              if (count == 0 && total > 0) return const SizedBox.shrink();
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: statusColor(status),
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    '$status ($count)',
                    style: AppTheme.bodyFont(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildGenreBreakdown(
    OtakuPalette p,
    List<MapEntry<String, int>> topGenres,
    int totalCount,
  ) {
    final paletteColors = [
      p.accent,
      p.info,
      p.success,
      p.gold,
      const Color(0xFF64748B),
    ];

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
            'Top Genres',
            style: AppTheme.displayFont(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              SizedBox(
                width: 120,
                height: 120,
                child: PieChart(
                  PieChartData(
                    pieTouchData: PieTouchData(
                      touchCallback: (event, response) {
                        setState(() {
                          if (!event.isInterestedForInteractions ||
                              response?.touchedSection == null) {
                            _touchedGenreIndex = -1;
                          } else {
                            _touchedGenreIndex = response!
                                .touchedSection!.touchedSectionIndex;
                          }
                        });
                      },
                    ),
                    sectionsSpace: 3,
                    centerSpaceRadius: 28,
                    sections: List.generate(topGenres.length, (i) {
                      final active = i == _touchedGenreIndex;
                      return PieChartSectionData(
                        color: paletteColors[i % paletteColors.length],
                        value: topGenres[i].value.toDouble(),
                        title: '',
                        radius: active ? 34 : 28,
                      );
                    }),
                  ),
                ),
              ),
              const SizedBox(width: 20),
              Expanded(
                child: Column(
                  children: List.generate(topGenres.length, (i) {
                    final entry = topGenres[i];
                    final pct = totalCount > 0
                        ? ((entry.value / totalCount) * 100).round()
                        : 0;
                    final color = paletteColors[i % paletteColors.length];
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              entry.key,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.bodyFont(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            '$pct%',
                            style: AppTheme.bodyFont(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
