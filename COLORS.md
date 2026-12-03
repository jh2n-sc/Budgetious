# COLORS.md

Color system for Budgetious. Canonical values are OKLCH (perceptually uniform);
the hex values are sRGB approximations for Flutter's `Color(0xAARRGGBB)`.

## Mood

Budgetious is about calm, private control over money. The palette is grounded and
reassuring, not fintech-navy or neon: warm-tinted neutrals, one restrained evergreen
action color, and a single warm amber accent used only for moments of attention
(savings goals met, over-budget warnings).

- Register: **product** — the interface is an instrument used daily.
- Strategy: **whisper** — neutrals carry the surface, one role color does the work,
  the accent stays rare.

## Semantic roles

### Light mode

| Role | OKLCH | Hex (approx) | Use |
| --- | --- | --- | --- |
| `canvas` | `oklch(0.975 0.004 155)` | `#F6F8F6` | App background |
| `surface` | `oklch(0.990 0.003 155)` | `#FBFDFB` | Cards, sheets, dialogs |
| `surface-variant` | `oklch(0.955 0.008 155)` | `#EFF3EF` | List tiles, elevated surfaces |
| `border` | `oklch(0.870 0.010 155)` | `#D5DED6` | Dividers, outlines |
| `border-strong` | `oklch(0.800 0.012 155)` | `#BCC9BE` | Focus-adjacent outlines |
| `text-primary` | `oklch(0.220 0.020 155)` | `#1E2B22` | Headings, body |
| `text-muted` | `oklch(0.450 0.015 155)` | `#5F6E62` | Secondary text, captions |
| `text-faint` | `oklch(0.600 0.012 155)` | `#8A968C` | Placeholders, disabled text |
| `primary` | `oklch(0.460 0.110 150)` | `#2A6E47` | Primary actions, active nav |
| `on-primary` | `oklch(0.985 0.005 150)` | `#F1FBF4` | Text/icons on primary |
| `primary-container` | `oklch(0.900 0.050 150)` | `#D2E8D7` | Selected chips, subtle fills |
| `on-primary-container` | `oklch(0.250 0.050 150)` | `#12341F` | Text on container |
| `accent` | `oklch(0.720 0.130 75)` | `#E0A400` | Goals met, over-budget highlight |
| `on-accent` | `oklch(0.200 0.040 75)` | `#3A2A00` | Text on accent |
| `success` | `oklch(0.460 0.110 150)` | `#2A6E47` | Confirmation (with icon/text) |
| `warning` | `oklch(0.720 0.130 75)` | `#E0A400` | Caution (with icon/text) |
| `error` | `oklch(0.550 0.190 25)` | `#C4483A` | Errors, destructive actions |
| `info` | `oklch(0.540 0.090 240)` | `#3B6FA8` | Neutral information |
| `focus` | `oklch(0.600 0.120 150)` | `#3E8A5B` | Focus ring, 3:1 contrast |
| `selection` | `oklch(0.900 0.050 150)` | `#D2E8D7` | Text selection, active rows |

### Dark mode

| Role | OKLCH | Hex (approx) | Use |
| --- | --- | --- | --- |
| `canvas` | `oklch(0.170 0.012 155)` | `#141B15` | App background |
| `surface` | `oklch(0.210 0.014 155)` | `#1D2620` | Cards, sheets, dialogs |
| `surface-variant` | `oklch(0.260 0.016 155)` | `#26312A` | List tiles, elevated surfaces |
| `border` | `oklch(0.330 0.018 155)` | `#3A4A3E` | Dividers, outlines |
| `border-strong` | `oklch(0.420 0.020 155)` | `#55685A` | Focus-adjacent outlines |
| `text-primary` | `oklch(0.920 0.008 155)` | `#E3EAE4` | Headings, body |
| `text-muted` | `oklch(0.700 0.012 155)` | `#A2B0A5` | Secondary text, captions |
| `text-faint` | `oklch(0.560 0.012 155)` | `#76827A` | Placeholders, disabled text |
| `primary` | `oklch(0.720 0.110 150)` | `#55B07A` | Primary actions, active nav |
| `on-primary` | `oklch(0.180 0.030 150)` | `#0D2817` | Text/icons on primary |
| `primary-container` | `oklch(0.320 0.050 150)` | `#1E4430` | Selected chips, subtle fills |
| `on-primary-container` | `oklch(0.900 0.050 150)` | `#CDE7D4` | Text on container |
| `accent` | `oklch(0.780 0.130 75)` | `#F2BC30` | Goals met, over-budget highlight |
| `on-accent` | `oklch(0.180 0.040 75)` | `#2E2200` | Text on accent |
| `success` | `oklch(0.720 0.110 150)` | `#55B07A` | Confirmation (with icon/text) |
| `warning` | `oklch(0.780 0.130 75)` | `#F2BC30` | Caution (with icon/text) |
| `error` | `oklch(0.700 0.150 25)` | `#E57A6B` | Errors, destructive actions |
| `info` | `oklch(0.700 0.090 240)` | `#6E9BD1` | Neutral information |
| `focus` | `oklch(0.760 0.120 150)` | `#6BC48F` | Focus ring, 3:1 contrast |
| `selection` | `oklch(0.320 0.050 150)` | `#1E4430` | Text selection, active rows |

## Desktop surface tokens

Windows/Linux screens read extra Yubico-style surface colors from a
`ThemeExtension<DesktopSurfaceTokens>` in [theme.dart](lib/app/theme.dart)
(`DesktopSurfaceTokens.of(context)`); every desktop scaffold uses
`canvasBackground` behind its workspace:

| Token | Light | Dark | Purpose |
| --- | --- | --- | --- |
| `canvasBackground` | `#F3F6F3` | `#101210` | Workspace canvas behind all 5 desktop screens |
| `sidebarBackground` | `#E7EFE9` | `#19201B` | Collapsible left rail (256px / 72px) |
| `statusPillBackground` | `#B8DDBF` | `#A8CFA0` | Storage & Sync stadium pill |
| `statusPillForeground` | `#12341F` | `#102615` | Text/icons on the status pill |
| `navActiveBackground` | `#D2E8D7` | `#2B3B2C` | Active stadium nav item |
| `navActiveForeground` | `#12341F` | `#E4EFE5` | Active nav item icon/label |
| `navHoverBackground` | `#12341F @ 8%` | `#E4EFE5 @ 10%` | Nav hover tint |

## Usage

- **60-30-10, rebalanced for product UI:** ~70% neutral surfaces, ~25% primary action
  and container fills, ~5% accent. If amber appears everywhere it is no longer an accent.
- **Never color alone.** Success, warning, and error must also carry an icon or label
  so they stay distinct under colorblind conditions.
- **Grayscale test:** primary, muted text, and borders must stay separable when chroma
  is removed. Lightness differences do the work before hue does.
- **Contrast:** body text sits on `canvas`/`surface` (near L 0.97+ in light, L 0.17-0.21
  in dark). Foreground lightness targets: light mode text `L <= 0.35`, dark mode text
  `L >= 0.70`.

## Flutter mapping

Define these as a `ColorScheme` so Material 3 components inherit them:

```dart
const colorScheme = ColorScheme(
  brightness: Brightness.light,
  primary: Color(0xFF2A6E47),
  onPrimary: Color(0xFFF1FBF4),
  primaryContainer: Color(0xFFD2E8D7),
  onPrimaryContainer: Color(0xFF12341F),
  surface: Color(0xFFFBFDFB),
  onSurface: Color(0xFF1E2B22),
  surfaceContainerHighest: Color(0xFFEFF3EF),
  outline: Color(0xFFD5DED6),
  outlineVariant: Color(0xFFBCC9BE),
  error: Color(0xFFC4483A),
  onError: Color(0xFFFFFFFF),
  // secondary/tertiary derive from accent/info roles
);
```

Prefer `ColorScheme.fromSeed(seedColor: Color(0xFF2A6E47))` for quick iteration,
then override the explicit role tokens above once the design is final.
