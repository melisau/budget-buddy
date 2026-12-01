# Mobile

- **Theme first (Flutter):** set `ThemeData` component themes (card, input, buttons, chip, list tile, navigation bar, bottom sheet, dialog, snackbar) and a `TextTheme`; screens then stop styling locally. Read colors from a `BuildContext` extension or `ColorScheme`, never as `const Color` in a screen: constants cannot follow dark mode.
- **Semantic pairs:** success and danger need separate light and dark values. One mid-green rarely passes 4.5:1 on both white and near-black.
- **Targets:** 48 dp with 8 dp between; avoid `VisualDensity.compact` and `shrinkWrap` tap targets on isolated controls.
- **Thumb reach:** main action at the bottom (FAB or sticky full-width button). List bottom padding is at least FAB + 32 so it hides nothing.
- **Navigation:** 3-5 destinations, labels always visible, state kept per tab. Bottom sheets for short tasks, full screens for long forms.
- **Text scaling:** test at 1.3x and 2x. Use `Flexible`/`Expanded`, and `FittedBox` only for hero amounts; no fixed heights around text.
- **Insets:** `SafeArea` and `viewInsets` so the keyboard never covers the focused field or submit button.
- **Feedback:** ripple on every tappable surface (`InkWell` inside `Material`, clipped to the card radius); skeletons for first load, pull-to-refresh afterwards.
- **Accessibility:** `tooltip` on icon buttons, `Semantics` for charts and progress, merged semantics for list rows.
- **Money:** `FontFeature.tabularFigures()`, locale-aware formatting, sign plus color.
- **Verify:** `flutter analyze`, `flutter test` (golden or `meetsGuideline(textContrastGuideline)` / `androidTapTargetGuideline`), then a device or emulator in both themes.
