---
name: saas-ui-design
description: Professional SaaS UI design for web (React, Next.js, Tailwind, CSS) and mobile (Flutter, React Native, responsive web) - 8px grid, type scale, WCAG 2.2 AA contrast, touch targets, component hierarchy and light/dark parity. Use this whenever the user builds, restyles, reviews or polishes any screen, component, theme or color, or says the UI looks amateur, cluttered, inconsistent, hard to read or "not professional" - also in Turkish ("arayüz", "tasarım", "ekranı güzelleştir", "daha profesyonel görünsün", "mobil görünüm", "kontrast") - even if they never say "design system".
---

# SaaS UI design

Make product screens look deliberate: few values, used consistently, with one clear thing to do per screen. Most UI that feels amateur is not missing decoration; it has too many almost-equal sizes, grays and radii. Remove variation before adding anything.

## Workflow

1. **Find the product's own system.** Read its theme files, tokens and shared components. Extend these; a second system next to the first makes inconsistency worse. Keep the brand color unless asked.
2. **Look before editing.** Run the app and capture the affected screens at 375 px and 1440 px, light and dark, with realistic data. Empty accounts hide most layout problems.
3. **Measure.** Run `python scripts/ui_audit.py <files or folders>` from this skill's folder. It reports off-grid spacing, tiny text and radius drift in CSS, TSX and Dart. Check a color pair with `python scripts/ui_audit.py --contrast "#66708b" "#ffffff"`.
4. **Fix from the bottom up:** tokens, then shared components, then individual screens. One token fix beats forty screen edits, and later screens inherit it.
5. **Verify** again with the same captures and the checklist below. Compute contrast; do not judge it by eye.

Read `references/web.md` for web work and `references/mobile.md` for Flutter or native work. For a product with both, read both: share color roles and scales, but keep each platform's own navigation and controls.

## Foundations

**Spacing.** Layout uses multiples of 8: 8, 16, 24, 32, 40, 48, 64. Use 4, 12 and 20 only inside components, where 8 is too coarse (icon to label, chip padding). 1-2 px is for borders and optical alignment. Space inside a group is smaller than space between groups; that is what makes grouping readable without boxes.

| Use | Mobile | Web |
|---|---|---|
| Page edge | 16 | 24-32 |
| Card padding | 16 | 24 |
| Between cards | 12-16 | 16-24 |
| Between sections | 24 | 32-48 |
| Label to field | 8 | 8 |

**Type.** Keep to 12, 13, 14, 16, 18, 20, 24, 28, 32 plus one display size for marketing. 12 is the floor; body is 14-16. Build hierarchy with weight and color before size. Use three weights at most. Line height is 1.5 for body and 1.2 for headings. Use tabular figures for money and aligned numbers so digits do not shift.

**Color.** Name by role: page, surface, soft, line, ink, muted, primary, on-primary, success, danger, warning. Reserve the brand color for actions, selection and links; reserve green and red for meaning. Never use color alone: add a sign, icon or word (`+`/`−` on amounts).

| Pair | Minimum (WCAG AA) |
|---|---|
| Text under 24 px (or under 18.7 px bold) | 4.5:1 |
| Larger text | 3:1 |
| Input border, icon with meaning, chart line, focus ring | 3:1 |

Test text against the *least* contrasting surface it sits on: a gray passing on white may fail on a soft panel. Disabled controls and decorative dividers are exempt. Dark mode is a separate palette, not an inversion: text on an always-dark banner must stay light in both themes, and a lightened brand color usually needs dark text on it.

**Shape and depth.** Three radii: 8 (controls, chips), 12 (buttons, inputs, tiles), 16 (cards, sheets), plus full pills. 24 is for hero or marketing surfaces. A nested radius is no larger than its parent's. Choose border or shadow for a resting card, not both; save shadow for things that float.

## Component hierarchy

- **One primary action per view.** Others are secondary (outline/soft), then tertiary (text). Destructive actions look secondary until the confirmation step.
- **One title per page.** Page title, then section title, then card title, with matching heading levels. A repeated title wastes the most valuable space.
- **Cards** contain one idea: label (muted, small), value (ink, large, tabular), context (muted). Do not nest bordered cards; use a divider or soft fill.
- **Lists:** leading icon, title + subtitle, right-aligned value. The whole row is the target. Truncate titles, never amounts.
- **Forms:** one column, visible labels, specific error under the field, submit label names the action ("Save budget", not "OK").
- **States:** every data view has loading (skeleton shaped like the content), empty (what it is + one action), error (what happened + retry) and populated. Every control has hover (web), focus-visible, pressed, disabled and busy.
- **Motion:** 150-250 ms, only to explain a change; honor reduced-motion.

Build in layers: tokens -> primitives (button, input) -> patterns (stat card, list row, page header) -> screens. If a screen needs a raw hex or a one-off size, ask whether a role is missing.

## Done checklist

- Audit script shows no new findings; text pairs pass in both themes
- Targets are at least 44x44 (iOS/web touch) or 48x48 (Android); nothing smaller than 24x24 anywhere
- Keyboard reaches everything in order, with a visible focus ring
- No horizontal scroll at 320 px; text survives 200% zoom / large system font
- Longest language (often German) and large amounts still fit
- Loading, empty and error states checked
- Behavior and copy unchanged unless requested; project lint and tests pass

Report what changed by layer, the before/after measurements, and anything not verified.
