# Brand

I chose direction A, **Tally close**: four upright strokes closed by one diagonal, the way a counted group of five is closed by hand. It connects to recording amounts and settling them, needs no currency sign or language, and means more for this product than a letter mark.

Production assets: `design/brand/final/`. Generator: `design/brand/build_brand.py`. Earlier explorations (B Folded R, C Round trip) stay in `design/brand/explorations/` for reference only.

## Symbol

Drawn on a 96 × 96 unit square. The same five strokes appear at every size; nothing is removed for small sizes.

| Part | Value |
|---|---|
| Upright strokes | 4 strokes, 13 units wide, 8.5 units apart, from y 20 to y 76, round ends |
| Diagonal | from (7, 76) to (89, 30), about 29 degrees, 13 units wide, round ends |
| Gap | the diagonal cuts a 3-unit clear gap on each side through the strokes; the gap is transparent, not painted |
| Check | the build fails if the cut leaves a stroke fragment smaller than 0.3 % of the canvas |

Refinements from the exploration: heavier strokes and wider gaps so the strokes stay apart at 16 px; a real cut-out gap so the mark reads in one colour; a diagonal that removes the first stroke's lower end cleanly instead of leaving a sliver.

Rendered checks (`design/brand/final/preview.png`): 16, 20, 24 and 48 px in light, dark and one colour; launcher tile; Android themed icon. At 16 px the strokes are about 2 px wide with 1.4 px gaps: recognisable, not crisp. From 20 px up the five strokes read clearly.

## Colours

| Name | Hex | Use |
|---|---|---|
| Ink | `#14213D` | strokes, wordmark |
| Paper | `#FBF8F1` | light background, icon background |
| Brand green | `#1E8E5A` | diagonal on light |
| Brand green on dark | `#4CC38A` | diagonal on Ink |

Brand green is separate from the app's Paid green, so the logo can change without changing what a payment looks like. The mark never depends on colour: the one-colour versions use the same cut.

## Wordmark and lockup

- Wordmark: **Fraunces**, weight 600, optical size 48, softness 30, tracking −6/1000 after kerning, converted to outlines in the SVG files.
- Horizontal lockup: symbol height = 2.4 × wordmark cap height; 12 units between the diagonal's end and the wordmark.
- Clear space: 14 units (one stroke plus one gap) on every side at 96-unit symbol size.
- Minimum size: symbol 16 px, lockup 96 px wide.
- The app's body text, controls and amounts stay in the platform font (Roboto on Android, San Francisco on iOS) for readability; Fraunces is used only in artwork.

## Files

| File | Use |
|---|---|
| `symbol.svg`, `symbol-dark.svg` | full colour on light and on dark |
| `symbol-mono.svg`, `symbol-reversed.svg` | one colour, and white on black |
| `wordmark.svg` | wordmark alone |
| `lockup.svg`, `lockup-dark.svg`, `lockup-mono.svg`, `lockup-reversed.svg` | horizontal lockups |
| Android `mipmap-*/ic_launcher*.png`, `mipmap-anydpi-v26/ic_launcher.xml` | legacy, adaptive (Paper background) and themed (monochrome) icons; the mark stays inside the 66 dp safe circle |
| iOS `AppIcon.appiconset/*.png` | every size in `Contents.json`, opaque, square (iOS applies the corner mask) |
| `web/public/favicon.svg`, `favicon.ico`, `apple-touch-icon.png`, `icon-192.png`, `icon-512.png` | website icons |
| `web/public/social-card.png` | 1200 × 630 link preview, brand only, used on public pages, never on statements |

## Rebuilding

1. Download `ofl/fraunces/Fraunces[SOFT,WONK,opsz,wght].ttf` from github.com/google/fonts and save it as `fraunces_Fraunces[SOFT,WONK,opsz,wght].ttf` in a folder.
2. `python3 -m pip install fonttools uharfbuzz cairosvg pillow`
3. From the repository root: `REMINDAM_BRAND_FONTS=/that/folder python3 design/brand/build_brand.py`

The script rewrites every file listed above and fails if the geometry check fails.

## Licences

Fraunces is licensed under the SIL Open Font License 1.1 (`design/brand/licences/Fraunces-OFL.txt`). It allows commercial use, including logos. The app does not bundle the font file; if it ever does, the licence text must ship with it.

## Similarity and limits

Before choosing, I looked for similar marks with a few web searches. Folded-page and string-on-finger ideas were dropped because Evernote and Google Keep use them. Tally marks are a common counting symbol, used by habit trackers and counters, so this mark is not unique in the world; it relies on its proportions, the cut-out diagonal and its colours. The searches were not a trademark search. Registering the name or the mark needs a proper search and advice.
