# Anime Collection Tracker

A sleek Flutter anime discovery, personal collection tracker, and arcade minigames application built with **Obsidian Dark** & **Washi Light** themes, cloud-synced watchlists via **Supabase**, and live anime metadata powered by **AniList GraphQL** (with **Jikan v4** fallback).

---

## Screenshots

### Discover (Dark & Light) · My Vault · Details

| Discover (Obsidian Dark) | Discover (Washi Light) | My Vault | Anime Details |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/discover_dark.png" width="210" alt="Discover Dark Mode" /> | <img src="docs/screenshots/discover_light.png" width="210" alt="Discover Light Mode" /> | <img src="docs/screenshots/vault.png" width="210" alt="My Vault" /> | <img src="docs/screenshots/details.png" width="210" alt="Anime Details" /> |

### Arcade · Curse Purge · Profile Passport

| Arcade Hub | Curse Purge (60fps) | Profile & Analytics |
| :---: | :---: | :---: |
| <img src="docs/screenshots/arcade.png" width="220" alt="Arcade Hub" /> | <img src="docs/screenshots/curse_purge.png" width="220" alt="Curse Purge Game" /> | <img src="docs/screenshots/profile.png" width="220" alt="Profile Passport" /> |

---

## Features

### Discover & Search
- **Hero Spotlight Carousel**: Featured airing shows with instant `+ Vault` / `In Vault` indicators.
- **Curated Shelves**: *Top Airing*, *This Season*, *Coming Soon*, and *Hall of Fame* populated via AniList GraphQL with Jikan v4 fallback and disk/memory SWR caching.
- **Genre Explorer & Format Search**: Instant filtering across 14 genres (`Action`, `Fantasy`, `Romance`, `Sci-Fi`, `Slice of Life`, etc.) and search filters (`All`, `TV`, `Movie`, `OVA`).

### My Vault (Cloud Collection)
- **Optimistic Supabase Sync**: Changes update immediately in UI state (`VaultProvider`) while persisting to Supabase.
- **One-Tap Progress**: Increment episodes directly from Vault cards (`+1 Ep`), auto-completing when reaching known episode counts.
- **List & Grid Views**: Toggle between compact poster grid and detailed progress cards, filter by status (`Watching`, `Waiting`, `Completed`, `Planned`, `Dropped`) and genre, and sort by Recent, Title, Rating, or Episodes.
- **For You Curator**: Personalized recommendations generated from your Vault ratings and favorite genres.

### Anime Details & Tracking Studio
- **Tracking Studio**: Interactive status pills, 5-star rating selector, Season & Episode steppers, and progress bar with debounced auto-save.
- **Rich Metadata**: Expandable synopsis, studio/source/duration/MAL rank metadata, Cast & Characters strip, and Similar Anime shelf.

### Arcade (4 Minigames + XP Ranks)
- **Curse Purge**: 60fps `Ticker` + `CustomPainter` katana slash arena with ribbon trails, particle bursts, combo multipliers, and Domain Fever (`x2`).
- **Who Am I?**: 10-round character identification trial with animated countdown ring, streak bonuses, and a `50/50` lifeline.
- **Title Scramble**: Multi-word anime title puzzle with tap-to-remove letter slots, Shuffle, Clear, and `-5` Hint.
- **Plot Detective**: Synopsis-based genre deduction with Studio/Era clues and post-answer poster reveal.

### Profile Passport & Themes
- **Otaku Passport**: Dynamic level & rank progression based on episodes watched plus cumulative Arcade XP.
- **Analytics**: KPI overview, stacked Vault status bar, interactive `fl_chart` genre donut chart, and recently added strip.
- **Dual Theme**: Instant toggle between **Obsidian Dark** and **Washi Light** with a single solid `#E11D48` Crimson accent.

---

## Tech Stack

- **Framework**: Flutter (`sdk: ^3.8.1`)
- **State Management**: `provider` (`HomeProvider`, `VaultProvider`, `ThemeProvider`)
- **Backend & Auth**: `supabase_flutter` + `google_sign_in` (PKCE flow)
- **Anime Data**: AniList GraphQL (`graphql.anilist.co`) + Jikan v4 REST (`api.jikan.moe/v4`)
- **UI & Charts**: `google_fonts`, `flutter_animate`, `cached_network_image`, `flutter_staggered_grid_view`, `fl_chart`, `shimmer`
- **Monetization**: `google_mobile_ads` (App Open & Native Ads, auto-disabled for premium profiles)

---

## Project Structure

```text
lib/
├── main.dart                     # App bootstrap, Splash, AuthGate, Theme & Providers
├── main_nav.dart                 # Floating frosted-glass bottom navigation dock
├── login_page.dart               # Google Sign-In & developer auth screen
├── home_page.dart                # Discover hub, hero spotlight, genre & search views
├── dashboard.dart                # My Vault collection, filters, quick +1 Ep, For You sheet
├── anime_details_page.dart       # Details header, Tracking Studio, characters, similar anime
├── profile_page.dart             # Otaku Passport, KPIs, charts, theme toggle, legal links
├── legal_page.dart               # Privacy Policy & Terms reader
├── recommendation_service.dart   # Genre-weighted anime recommendation engine
├── theme/
│   └── app_theme.dart            # OtakuPalette ThemeExtension (Obsidian Dark & Washi Light)
├── widgets/
│   └── otaku_widgets.dart        # Shared glass, poster, pressable, and empty-state widgets
├── providers/
│   ├── home_provider.dart
│   └── vault_provider.dart
├── repositories/
│   ├── anime_repository.dart     # AniList GraphQL + Jikan v4 client with caching
│   └── vault_repository.dart     # Supabase `anime` CRUD repository
├── services/
│   ├── theme_provider.dart
│   └── arcade_stats_service.dart
└── game/
    ├── minigames_page.dart       # Arcade hub & XP ranking
    ├── ninja_strike_game.dart    # Curse Purge 60fps katana arena
    ├── character_quiz_game.dart  # Who Am I? character trial
    ├── title_scramble_game.dart  # Title Scramble word puzzle
    └── genre_guesser_game.dart   # Plot Detective synopsis quiz
```

---

## Getting Started

1. **Clone the repository**
   ```bash
   git clone https://github.com/MrishadK/Maskedrealm.git
   cd Maskedrealm
   ```

2. **Configure environment variables**
   Copy `.env.example` to `.env` and fill in your Google OAuth Web Client ID:
   ```bash
   cp .env.example .env
   ```

3. **Install dependencies**
   ```bash
   flutter pub get
   ```

4. **Run static checks & tests**
   ```bash
   flutter analyze
   flutter test
   ```

5. **Run on device or emulator**
   ```bash
   flutter run
   ```
