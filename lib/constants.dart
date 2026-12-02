import 'package:flutter/material.dart';

// ─── BRAND TOKENS (Single Solid Crimson Accent + Neutral Surfaces) ────────────
const Color kPrimaryColor = Color(0xFFE11D48);
const Color kSecondaryColor = Color(0xFFE11D48);
const Color kDarkBg = Color(0xFF0B0C10);
const Color kCardBg = Color(0xFF161821);
const Color kSurfaceColor = Color(0xFF252836);
const Color kTextColor = Color(0xFFF5F6F8);
const Color kTextSecondary = Color(0xFFA2A8B8);
const Color kBorderColor = Color(0xFF2B2F3E);
const Color kAccentColor = Color(0xFFE11D48);
const Color kGoldAccent = Color(0xFFF59E0B);

// ─── ANIME STATUSES ───────────────────────────────────────────────────────────
const List<String> kAnimeStatuses = [
  'Watching',
  'Waiting',
  'Completed',
  'Planned',
  'Dropped',
];

// ─── DISCOVER GENRE FILTER CHIPS ──────────────────────────────────────────────
class GenreChipOption {
  final String label;
  final int? genreId;
  const GenreChipOption(this.label, this.genreId);
}

const List<GenreChipOption> kDiscoverGenres = [
  GenreChipOption('All', null),
  GenreChipOption('Action', 1),
  GenreChipOption('Adventure', 2),
  GenreChipOption('Comedy', 4),
  GenreChipOption('Drama', 8),
  GenreChipOption('Fantasy', 10),
  GenreChipOption('Mystery', 7),
  GenreChipOption('Psychological', 40),
  GenreChipOption('Romance', 22),
  GenreChipOption('Sci-Fi', 24),
  GenreChipOption('Slice of Life', 36),
  GenreChipOption('Sports', 30),
  GenreChipOption('Supernatural', 37),
  GenreChipOption('Thriller', 41),
];

// ─── HELPERS ──────────────────────────────────────────────────────────────────
Color statusColor(String status) {
  switch (status) {
    case 'Watching':
      return const Color(0xFF10B981); // Emerald
    case 'Completed':
      return const Color(0xFF0EA5E9); // Sky Blue
    case 'Dropped':
      return const Color(0xFFEF4444); // Crimson Red
    case 'Waiting':
      return const Color(0xFF14B8A6); // Teal (no purple)
    case 'Planned':
    default:
      return const Color(0xFFF59E0B); // Amber
  }
}

IconData statusIcon(String status) {
  switch (status) {
    case 'Watching':
      return Icons.play_circle_filled_rounded;
    case 'Completed':
      return Icons.check_circle_rounded;
    case 'Dropped':
      return Icons.cancel_rounded;
    case 'Waiting':
      return Icons.hourglass_bottom_rounded;
    case 'Planned':
    default:
      return Icons.bookmark_rounded;
  }
}
