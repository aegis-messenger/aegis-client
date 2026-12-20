# Aegis 1.0.0 Design System (Material You & Customization)

## 1. Color Modes & Accents
- **Theme modes:** `System`, `Light`, `Dark`, and **AMOLED Pure Black** (`#000000` surface, `#111317` containers).
- **Built-in accents:** `Jade`, `Olive`, `Ocean`, `Violet`, `Rose`, `Amber`, `Mint`.
- **Portable themes (`.aegistheme` JSON):** Schema v1 export/import via `AegisThemePreset` in `app/lib/appearance.dart`.

## 2. Icon Packs (`AegisIconPack`)
UI icons resolve through `AegisIcons` tokens with 4 built-in packs:
- `materialRounded` (default)
- `solar`
- `phosphor`
- `minimalOutline`

## 3. Density & Geometry
- **Density presets (`AegisDensity`):** `compact`, `comfortable`, `cozy`.
- **Bubble radius:** configurable `10px`, `14px`, `18px`, `22px`.
- **Avatar shapes (`AegisAvatarShape`):** `circle`, `squircle`, `roundedSquare`.

## 4. Plugin UI Extension Points
- **Settings → Plugins** (`PluginsPage`): displays installed Dart plugins, requested permissions, enable/disable switches, and interactive slash-command testing.
