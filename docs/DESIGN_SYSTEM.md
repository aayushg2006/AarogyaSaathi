# Aarogya-Saathi design system

**Feel:** a trusted neighbourhood chemist's counter, not a tech demo. Warm paper, indigo ink, one turmeric accent. Calm, plain, respectful. Indian in material and manners, not in clip-art.

## 1. Principles
1. **The journey is home.** The first screen shows "what's next" from the patient's own instructions. The assistant is a tool you reach (centre mic), not the whole app.
2. **One primary action per screen.** Everything else is secondary (outlined) or tertiary (text).
3. **Say where things came from.** Every fact shows its source: "Parche se", "Aapne bataya", "DEMO".
4. **Built for 65-year-old thumbs and eyes.** 56 dp targets, 16–18 sp body text, labels always visible, works at 1.4× text scale.
5. **Indian by default.** Hindi first, `aap` register, ₹, `d MMM` dates, 12-hour time with subah/dopahar/shaam/raat, medical terms kept in English ("CBC", "Thyroid Profile").

## 2. Colour (see `lib/app/theme/colors.dart`)
| Token | Hex | Use |
|---|---|---|
| paper | #FAF6EF | App background (unbleached khadi) |
| card | #FFFDF8 | Cards, bottom bar |
| sunken | #F2ECE1 | Inputs, pressed |
| line | #E6DCCB | All borders/dividers (1 px) |
| ink / inkSoft / inkFaint | #1F2A30 / #55616A / #8A939A | Text |
| **neel** (indigo) | #26387A | Primary buttons, selected tab, headings accents |
| **haldi** (turmeric) | #D9961A | The mic and "today/next" accent only |
| neem (green) | #2F6B4F | Done / confirmed |
| mitti (terracotta) | #B0583C | Unclear / needs attention |
| sindoor (red) | #AD2A1F | Emergency only |
| mor (peacock teal) | #0E6E73 | Links, information |

Rules: flat fills only. **No gradients, no shadows, no glass, no purple.** Status = icon + word + colour, never colour alone. Tints (`*Tint`) are for chip backgrounds only.

## 3. Type
- **Mukta** (Ek Type, Mumbai) for everything: one family covers Latin and Devanagari, so Hindi/Marathi/English feel like one voice.
- **Tiro Devanagari Hindi** only for the wordmark "आरोग्य साथी" and, optionally, the greeting.
- Scale (sp): display 30 · headline 26/22 · title 20/18/16 · body 18/16 · small 14 · label 17/15/13. Two weights in practice: 400 and 600/700.
- Devanagari needs line-height ≥ 1.4; never clip matras — test every screen in hi and mr.

## 4. Shape, space, elevation
- Radius: 8 (buttons, inputs) · 14 (cards) · pill (chips).
- Spacing scale 4/8/12/16/24/32; page padding 20.
- **Elevation 0 everywhere.** Separation comes from 1 px `line` borders and spacing.
- Cards may carry a 4 px left accent strip: haldi = next step, mitti = needs attention, neem = done.

## 5. The one motif
`ToranDivider`: a thin line of alternating small diamonds and dots, in `line` colour, under the page title on Today. Maximum once per screen. No mandalas, paisleys, rangoli backgrounds, flags, temples or tricolour.

## 6. Navigation
- Bottom bar: **Aaj · Safar · [mic] · Parche · Khojein** — always labelled, 72 dp tall, mic in haldi in the centre.
- Voice opens full-screen (dismiss with ✕); transcript appears in an editable field before anything is sent.
- Max depth 2 from any tab. Back always works. No hamburger menus.

## 7. Components (in `lib/core/widgets/widgets.dart`)
PaperCard · StatusChip · SectionHeader · DemoBadge · ToranDivider. Add new shared widgets there; no one-off styling inside screens.

Patterns to build:
- **Confirm sheet** (bottom sheet): what will be saved, source, big "Haan, save karein" + "Nahi" — used for every write.
- **Field review row** (prescription): label · extracted text · status chip · edit icon. Unclear rows get the mitti strip and the fixed message "Unable to read — please confirm with your pharmacist/doctor."
- **Facility card**: type icon, name, DEMO badge if demo, "~1.2 km" (always "approx."), services as small chips, last-verified date, two buttons: Call, Directions.
- **Emergency banner**: sindoor tint, phone icon, one sentence, "112 par call karein" button. Never dismissible on the same screen.

## 8. Voice & copy
- Respectful `aap`, short sentences, like a pharmacist explaining. No "I'm your AI assistant", no emojis, no exclamation marks in medical contexts.
- Assistant replies render as cards with sources, not chat bubbles.
- Example: "Aapka Thyroid Profile abhi baaki hai. Paas ke 2 lab mein yeh test listed hai." Not: "Great question! 🎉 Here's what I found…"

## 9. "Does this look AI-generated?" checklist (reject if any is true)
- Purple/blue gradient, glow, glassmorphism, neon, or drop shadows
- ✨ sparkle, robot, brain or magic-wand icons; "AI-powered" badges
- Home screen is an empty chat box
- Generic stock illustrations of smiling doctors/3D blobs
- Inter/Roboto default typography, centre-aligned paragraphs, emoji bullets
- Everything in rounded cards with identical spacing and no hierarchy

## 10. Imagery
Prefer none. If needed later: simple 2-colour line illustrations (neel on paper) of real Indian contexts (a chemist counter, a path-lab token slip), commissioned or drawn — not AI-generated.
