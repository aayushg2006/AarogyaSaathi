---
name: aarogya-ui
description: Use whenever creating or changing any Flutter screen, widget, colour, text style, copy or navigation in Aarogya-Saathi. Applies the India-centric, non-AI-looking design system.
---

# Aarogya-Saathi UI rules

Read `docs/DESIGN_SYSTEM.md` once per session, then apply:

1. **Tokens only.** Colours from `AsColors`, spacing from `AsSpace`, radius from `AsRadius`, sizes from `AsSize`, text from `Theme.of(context).textTheme`. No hex literals or magic numbers in screens.
2. **Shared widgets first.** Use `PaperCard`, `StatusChip`, `SectionHeader`, `DemoBadge`, `ToranDivider`. If a pattern repeats twice, add it to `lib/core/widgets/` instead of styling inline.
3. **Flat.** elevation 0, no shadows, no gradients, no blur, no purple. Borders are 1 px `AsColors.line`.
4. **Accessible.** Tap targets ≥ 56 dp, visible labels on every nav item, `Semantics` on icon-only controls, status = icon + word + colour. Check layouts at text scale 1.4 and in Devanagari (hi, mr).
5. **Copy.** Every user-facing string goes through `tr(lang, key)` (later .arb). Hindi first, respectful `aap`, no emojis, no "AI assistant" self-reference, medical terms stay in English.
6. **Sources and honesty.** Show where each fact came from; sample data shows `DemoBadge`; distances say "approx."; never show availability we have not verified.
7. **Writes need a confirm sheet.** Any save/reminder/status change goes through the confirm bottom sheet pattern.
8. **Haldi is precious.** Turmeric is only for the mic and the single "next step" accent. Sindoor is only for emergencies.

Before finishing a UI task, run the checklist in DESIGN_SYSTEM.md §9 against the screen and say which items you checked. If the `frontend-design` plugin is installed, use it for layout/hierarchy critique but these rules win on palette, type and tone.
