# Anime Collection Tracker

![Flutter](https://img.shields.io/badge/Flutter-SDK%20%5E3.8.1-02569B?logo=flutter&logoColor=white) ![Supabase](https://img.shields.io/badge/backend-Supabase-3FCF8E?logo=supabase&logoColor=white) ![AniList](https://img.shields.io/badge/data-AniList%20GraphQL-02A9FF?logo=anilist&logoColor=white)

**Discover anime, track your collection and play arcade minigames in one Flutter app.**

Watchlists sync to the cloud through Supabase, and live metadata comes from AniList, with Jikan v4 as a fallback. Switch between the **Obsidian Dark** and **Washi Light** themes, both with a Crimson `#E11D48` accent.

[Screenshots](#screenshots) · [Features](#features) · [Tech Stack](#tech-stack) · [Getting Started](#getting-started) · [Project Structure](#project-structure)

## Screenshots

| Discover (Dark) | Discover (Light) | My Vault | Anime Details |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/discover_dark.png" width="210" alt="Discover in dark mode" /> | <img src="docs/screenshots/discover_light.png" width="210" alt="Discover in light mode" /> | <img src="docs/screenshots/vault.png" width="210" alt="My Vault" /> | <img src="docs/screenshots/details.png" width="210" alt="Anime details" /> |

| Arcade Hub | Curse Purge | Profile & Analytics |
| :---: | :---: | :---: |
| <img src="docs/screenshots/arcade.png" width="210" alt="Arcade hub" /> | <img src="docs/screenshots/curse_purge.png" width="210" alt="Curse Purge game" /> | <img src="docs/screenshots/profile.png" width="210" alt="Profile passport" /> |

## Features

### 🔍 Discover & Search
- **Hero spotlight:** Featured airing shows with `+ Vault` and `In Vault` indicators.
- **Curated shelves:** *Top Airing*, *This Season*, *Coming Soon* and *Hall of Fame*, with disk and memory SWR caching.
- **Filters:** Browse 14 genres and search by format (`All`, `TV`, `Movie`, `OVA`).

### 🗄️ My Vault
- **Optimistic sync:** The UI updates immediately while changes save to Supabase.
- **One-tap progress:** `+1 Ep` from any card, auto-completing at the final known episode.
- **Flexible views:** List or grid, filtered by status and genre, sorted by Recent, Title, Rating or Episodes.
- **For You:** Recommendations based on your ratings and favorite genres.

### 🎬 Anime Details
- **Tracking Studio:** Status pills, 5-star rating, season and episode steppers, progress bar and debounced auto-save.
- **Rich metadata:** Synopsis, studio, source, duration, MAL rank, characters and similar anime.

### 🕹️ Arcade

| Game | Challenge |
|---|---|
| **Curse Purge** | 60fps katana slashing with combos and Domain Fever (`x2`) |
| **Who Am I?** | 10-round character quiz with a timer, streaks and `50/50` |
| **Title Scramble** | Rebuild anime titles, with Shuffle, Clear and Hint |
| **Plot Detective** | Guess the genre from a synopsis and studio/era clues |

### 🪪 Profile Passport
- **Ranks:** Level up from episodes watched and Arcade XP.
- **Analytics:** KPIs, status breakdown, genre donut chart and recent additions.

## Tech Stack

| Layer | Tools |
|---|---|
| **Framework** | Flutter (`sdk: ^3.8.1`) |
| **State** | `provider` |
| **Backend & auth** | `supabase_flutter`, `google_sign_in` (PKCE) |
| **Anime data** | AniList GraphQL, Jikan v4 REST |
| **UI & charts** | `google_fonts`, `flutter_animate`, `cached_network_image`, `flutter_staggered_grid_view`, `fl_chart`, `shimmer` |
| **Ads** | `google_mobile_ads` (App Open and Native, off for premium profiles) |

## Getting Started

```bash
# 1. Clone
git clone https://github.com/MrishadK/Maskedrealm.git
cd Maskedrealm

# 2. Configure: add your Google OAuth Web Client ID to .env
cp .env.example .env

# 3. Install
flutter pub get

# 4. Check and test
flutter analyze
flutter test

# 5. Run on a device or emulator
flutter run
```

## Project Structure

<details>
<summary>View the <code>lib/</code> tree</summary>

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

</details>
