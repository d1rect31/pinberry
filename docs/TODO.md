# Pinberry To-Do

### 1. UI & Theme
- [x] **Global Color Palette & 45° Gradients**
  - Centralized palette tokens (`AppPalette`) in `lib/core/theme.dart`.
  - Added 6 curated theme presets + 45° screen coordinate gradient generation.
- [x] **Light Theme & Dark Theme Switcher**
  - Full Light and Dark Mode support with dynamic `ThemeMode` switcher (System, Dark, Light) persisted in secure storage.
- [x] **Text**
  - Rephrase text fields for own needs.
- [x] **App Logos & Branding**
  - Created Python asset generation script `scripts/generate_icons.py` leveraging `resvg`.
  - Generated all Android density launcher icons (`mipmap-mdpi` through `mipmap-xxxhdpi`), Web icons (192, 512, maskable, favicon), and in-app multi-res PNGs/SVGs.
  - Implemented `flutter_svg` with transparent in-app vector logo in AppBar header and Login screen.
- [x] **Telegram-Style Pattern Background**
  - Added seamless doodle pattern texture (`assets/images/pb_bg.png`) overlay on feed, favourites, profile, and album detail screens with infinite tiling (`ImageRepeat.repeat`).
  - Masked using `ShaderMask` with corner-to-corner linear gradient (`Alignment.topLeft` to `Alignment.bottomRight`) blending theme's `primaryColor` and `secondaryColor`.
  - Intentionally ignores `isGradientEnabled` switch so pattern always maintains its vibrant 2-color gradient.
  - Sits on top of the base scaffold background color with subtle 8% opacity (`0.08`), fully non-blocking with `IgnorePointer`.
  - Configurable and toggleable under Profile Settings with secure persistence.
- [~] **Move all styling in separate files for easier management and reusing variables**
  - [x] **app_dimensions.dart** for all size related values like margins, paddings, border radii, etc. Centralized in `lib/core/app_dimensions.dart` with semantic grouping for buttons, cards, sheets, dialogs, inputs, chips, checkmarks, avatars, and spacing.
  - [x] **app_strings.dart** for all user-facing strings and dynamic formatters, centralized in `lib/core/app_strings.dart` and futureproofed for i18n/l10n.
  - **app_styles.dart** for all other styling values, themes, gradients, etc.
- [x] **Multilanguage support**
  - [x] Russian
  - [x] Chinese
  - Dropdown menu in settings screen and change current language
  - **app_strings_ru.arb** for Russian language
  - **app_strings_ch.arb** for Chinese language
  - Update all strings in app_strings.dart to support multiple languages
  

---

### 2. Pins & Organization
- [x] **Autotags & Tag Management**
  - Integrated Cloudflare Workers AI vision auto-tagging with client-side downscaling (max 512px).
  - Interactive tag chips with removal, sparkly re-generation button, and manual custom tag addition in upload screen.
  - Display clickable tag chips under pin descriptions for instant tag-based feed search and filtering.
- [x] **Edit Pin Functionality**
  - Added "Edit Pin" sheet to update title, description, tags, and album assignment on existing pins.
  - Added "Save to Collection" sheet to quickly bookmark any pin into user albums directly from pin view.
  - Syncs updates immediately across the feed, collections, and in-memory cache without full reload.
- [x] **Album System & Related Photos**
  - Create, view, and manage custom albums/boards in PocketBase.
  - Multi-select mode for removing photos: long-press on a pin enters selection mode with checkmark bubbles in the top-right corner to select and batch-remove.
  - Adding photos: opens a selection sheet with search functionality to quickly find pins, displaying checkmark bubbles to select and add.
  - Album displays as a collage card in feeds with 2x2 preview thumbnails, darkened center, title, and +N count.
  - Separate AlbumDetailScreen with dedicated masonry grid.
- [x] **Filtering system**
  - Minimal list with checkmarks to the left: Newest First ↓, Oldest First ↑, Photos, Videos, Liked, Albums.
  - Newest and Oldest flip-flop when selected; turning both off defaults to normal random grid (@random).
  - Media & attribute filters allow selecting Photos, Videos, Liked, or Albums in any combination; selecting none or all applies no restrictions.
  - Active filter badge indicator on the AppBar filter button when any filter is active.
  - Same filtering system integrated into Album pin selection (`AddPhotosScreen`), including Liked pins and excluding Albums to prevent recursion.
- [x] **Add a "Related photos" recommendation row/grid at the bottom of `PinDetailScreen`.**
  - "More like this" section below comments with 2-column masonry grid.
  - Relevance ranking based on shared tags, album co-occurrence, and dominant color similarity with PocketBase query and fallbacks.
- [x] **Add a "Comment" section to `PinDetailScreen`.**
  - Comments can be added by any authenticated user with user expand.
  - Comments displayed in a sleek, minimalist list below the pin details.
  - Comments can be deleted by comment author or pin owner (with confirmation dialog).
  - PocketBase `comments.pin` has `cascadeDelete: true`, deleting all comments when a pin is deleted.
  - Deleting a comment instantly removes it from the list.
- [x] **Liking system**
  - Users can like pins inside pin view with optimistic 0ms latency.
  - Likes can be liked and unliked with PocketBase sync and unique index deduplication.
  - Animated bouncing heart with count in Action Toolbar and AppBar.
  - Subtle liked indicator badge on pin cards in feed.
- [x] **Favourites**
  - Heart button on the bottom left to open a separate window with all liked pins in masonry grid.
  - Here user can manage their albums and likes. 
  - Two sections: 
    - Collections which can be scrolled to the right overflowing horizontally.
    - Likes which is displayed under the collections as a normal masonry grid.
    - Albums display naturally in the feed and favourites screen.
- [x] **Randomize feed**
  - Randomize feed on pull-to-refresh or window open.
  - Randomize feed on app start also.
---

### 3. User & Profile
- [x] **Profile & Appearance Settings Window**
  - Dedicated standalone profile screen (`ProfileScreen`) to edit Display Name, Username, and Avatar photo with PocketBase sync.
  - Theme mode selector, 45° gradient toggle, and **"Custom"** 45° dual-color palette picker.
