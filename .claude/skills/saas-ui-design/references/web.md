# Web

- **Breakpoints:** design at 375 first, then 768, 1024, 1440. Cap content near 1200-1280 px; cap prose near 70 characters.
- **App shell:** sidebar from 1024 px; bottom navigation with 3-5 items on phones. Account for `env(safe-area-inset-bottom)` and leave content padding so the last row clears the bar.
- **Grids:** `repeat(auto-fit, minmax(min(100%, 240px), 1fr))` avoids most breakpoint code. Add `min-width: 0` to grid/flex children that hold text.
- **Controls:** 40 px high with a mouse, at least 44 px under `(pointer: coarse)`. Keep inputs at 16 px text on touch or iOS zooms in.
- **Focus:** `:focus-visible { outline: 2px solid var(--ring); outline-offset: 2px }`. Never remove an outline without a replacement.
- **Tokens:** CSS custom properties per role, overridden once under `.dark`. Components never name a theme.
- **Type:** `rem` for sizes so user settings work; `font-variant-numeric: tabular-nums` on money; `text-wrap: balance` on headings.
- **Tables:** become stacked rows on phones; right-align numbers.
- **Semantics:** button for actions, anchor for navigation; `aria-current="page"` on active nav; `aria-label` on icon-only buttons; `aria-live` for async results.
- **Tailwind:** prefer scale utilities (`gap-4`) to arbitrary values (`gap-[15px]`). Its reset strips heading weight and size, so set both explicitly. Unlayered CSS beats utilities: check before adding a class that seems to do nothing.
