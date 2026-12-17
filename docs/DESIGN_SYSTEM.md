# Design system

Code: `ShopVisits/DesignSystem`. Colours: `ShopVisits/Resources/Assets.xcassets`.

## The golden ratio, and where it stops

We use 1.618 for **spacing and proportions**. Apple's Human Interface Guidelines decide **text sizes, tap targets and system controls**, because those must adapt to each person's settings. Where the two conflict, Apple's guidelines win.

| Where | Golden ratio |
| --- | --- |
| Spacing | Fibonacci steps, each about 1.618 times the last |
| Sign-in screen | Artwork and title 61.8%, actions 38.2% |
| Summary card | Text 61.8%, progress ring 38.2% |
| Artwork | A 1.618:1 rectangle with its spiral |

## Tokens

| Spacing | xs | s | m | l | xl | xxl |
| --- | --- | --- | --- | --- | --- | --- |
| Points | 5 | 8 | 13 | 21 | 34 | 55 |

- **Corners:** 13 for controls, 21 for cards.
- **Targets:** at least 44 points; main buttons are 55 high.

| Colour | Light | Dark | Use |
| --- | --- | --- | --- |
| Brand | `#0B6B5D` | `#4FD1B5` | Main buttons, links, selection |
| OnBrand | `#FFFFFF` | `#06231E` | Text on Brand |
| Success | `#1B6B3A` | `#5BD68A` | Synced |
| Warning | `#8A4500` | `#FFB454` | Not synced yet |

Each also has a high-contrast version. Backgrounds and other text use system colours. `DesignSystemTests` checks that brand, badge and button text reaches 4.5:1 contrast in all four appearances.

**Text** uses only system styles (`.largeTitle`, `.title2`, `.headline`, `.subheadline`, `.footnote`), so it follows the person's chosen size.

## Components

| Component | Use it for |
| --- | --- |
| `.buttonStyle(.primary)` | The one main action on a screen |
| `.bottomAction { }` | Pinning that action within thumb reach |
| `GoogleButtonStyle` | Google sign-in only; colours follow Google's branding |
| `StatusBadge` | Status, always as an icon and words |
| `GoldenSplit` | Two views at 61.8% and 38.2% |
| `ProgressRing` | Progress, with the same fact in text beside it |
| `GoldenSpiral` | Decoration |
| `OutcomePicker`, `FeatureTiles` | Choosing from a few options: an icon, words and a checkmark |

## Rules

1. Use tokens, not raw numbers.
2. One primary button per screen.
3. Never show meaning by colour alone.
4. At accessibility text sizes, stack side-by-side content.
5. Leave Liquid Glass to system bars and menus; don't add it to content.
6. Respect Reduce Motion.
