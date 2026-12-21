# شکوفه · Dermis design and motion guide

## Approved reference

Design ۳, **شکوفه** (Bloom), is the only app skin. The reference is the Bloom view in [design/index.html](design/index.html) at revision `06ec68c`, with [studio.css](design/studio.css) and [studio.js](design/studio.js). Keep those reference files unchanged. Compare the interior of each 390 × 806 frame at normal text scale. The outer website, style selector, device frame, example disclaimer and desktop gutters belong to the comparison tool. On phones use the safe viewport. Never add a second phone frame.

Retain the compositions, icon paths, weights, layering, proportions, image crops, palette and positions. Motion always resolves to the approved still. Use real user data, dates, measurements, steps and available actions. Never seed a real account with demo results or invent a percentage to match an illustration.

## Foundations

- Persian RTL throughout. Use start and end for placement. Keep physical coordinates for photos, light sources and artwork. Saturday begins the week. Display Solar Hijri dates and Persian digits including ۰ and ٪. Keep Gregorian day keys in storage. Isolate Latin runs. The back chevron points right. Do not reflect clocks, check marks, portraits or products.
- Write short, warm, professional Persian with شما. Retain the requested welcome line and the exact English creator signature. Use Persian ی and ک and correct نیم‌فاصله. Treat observations as estimates. Keep the user in control of photos, storage, provider requests and reminders. Only the first welcome uses the supplied high-five emoji.
- Use Vazirmatn VF with explicit weight axes, zero tracking and upright text. Body 14/1.7, buttons 14 at 550, secondary labels and clocks 12 at 470, strip and metric captions 11 at 550, strong labels 15–16 at 680 and section headings 17 at 740. Alexandria VF titles use 21/1.4 at 730 and the hero percentage uses 36 at 650. Compact titles use 19. The creator quote may pair Markazi Text with Vazirmatn. Maximum two text families per screen.
- Ink `#24202A`, muted `#635B6C`, lilac `#CDB9E8`, soft `#E8DFF4`, sand `#F3E9D8`, glass `#FFFFFFD9`. Use white highlights and one accent. No button outlines, section strokes, dividers or extra badges. Preserve accessible focus and legible photo gradients.
- Canvas runs 160° from `#E4DCF1` to `#F7F2F3` at 84%. Layer an elliptical `#FAF7FD` light at 25% × 20% fading to transparent at 44%, with faint fixed grain. Keep shadows soft, with a white upper reflection and `#66518514` at y 10, blur 26. Cards use radius 30. Pills and circles use full rounding.
- Use 16 horizontal insets, 26 top, 10 gaps and at least 44 × 44 per control. Honor safe areas and larger type. Scroll content when needed. Widen the calendar into the gutters on narrow screens to preserve all seven targets. Support the compact phone variant below 461 wide and up to 840 high. Follow the CSS breakpoints, with reduced vertical padding and 74-high rows. Keep the bottom controls clear.

## Three main views

1. **خانه** — Date above the greeting, bell and 44 circular avatar opposite. Avatar opens فضای من. Bell opens reminder controls. The 240-high stage uses a radial cream light on a 145° lavender gradient (`#E1D3EF`, `#EEE7F7` at 62%, `#CFBFDF`). Place today’s completion and روتین من on the right. Place a tilted gold tube, a tilted lilac serum and an upright pale jar on a lit elliptical plinth on the left. Retain reflective bands, dark caps, shadows and depth order. Show قدم‌های امروز opposite the calendar link. The 26-radius translucent tray has five equally spaced 46 × 46 icon tiles with radius 18, caption below and lilac check for completed steps. Allow horizontal scrolling for longer routines. Below, a 160-high pair shows the latest portrait with a dark lower gradient on the right and the next product with a warm highlight on the left. The first-use state offers camera and gallery. Never present the editorial portrait as a real scan.
2. **تقویم** — Month and year over تقویم مراقبت, opposite the reminder bell. Tap the heading for date selection. The summary repeats the three products at small scale, with the date, full-day counts and a 5-high RTL progress track (`#A48AC4` on `#E8E4EB`). Follow with seven day buttons, letter above number, a small dot for recorded steps and a lifted white capsule for the selected day. Morning and night share a 52-high pale rail, with a white active pill. Rows are at least 94 high, separated by 10. From the right, show a 28 circle, 24 sequence number, name and description, time, then product. Preserve actual order, past routines and optional reminders. Future dates are read-only.
3. **بررسی عکس** — Inset the portrait 12, use 4:5 with radius 34 and a dark upper gradient. Overlay the date and پوست از نزدیک in white between 44 glass back and eye buttons. Use 13 dots with a 5 translucent halo, a thin white leader and one dark caption. Anchor to real measured locations with the same crop transform as the image. The eye hides marks. Place the glass sheet 20 from the sides, overlapping the image by 24, with radius 30, 20 vertical and 12 horizontal padding. Pair برآورد از روی عکس with a sparkle. Present five tappable metric pills, one selected, an observation and a muted light/angle caveat. Reflect unavailable data explicitly. Keep maps, layers, history, saving, AI and detailed reports reachable without obscuring the portrait.

## Navigation and other surfaces

The floating bar has exactly three destinations in RTL order. Use a centered glass pill, white at 79% without a live backdrop blur, 6 internal padding, 8 gaps, y 6 shadow with blur 24 and a 44-high active ink capsule. Inactive buttons are 50 wide. Active width equals label width plus 22 icon, 6 gap and 36 padding. Only the active label appears. Bottom gap 18, or 10 on phones. Keep the pill stationary above page motion. Never show it over a locked scan, onboarding or a modal.

Use shared canvas, panels, typography and controls for onboarding, profile, settings, AI, history, comparisons, maps and reports. Use the avatar for settings, history and guide access. Keep technical details behind explicit actions. Product drawings are local. Keep the original skin colors and map legends intact. Empty, denied, disconnected, cancelled and saving states must stay readable and actionable. Preserve the offline path, provider confirmation and the ability to delete keys without changing plans.

## Motion specification

Motion conveys where the user went, what changed and what is still running. Timings below describe independent tracks. Never delay an action to play an effect.

| Interaction | Independent tracks and timing | Final state |
| --- | --- | --- |
| Opening credit | Use the supplied launcher artwork. Fade and lift it 10 px over 450 ms. Start the signature 100 ms later while private settings load concurrently. | `made with love and care by <JelofenTheDev./>` |
| Welcome | Resolve blur 12 → 0 in 300 ms. Fade and move down into the feature sequence in 290 ms. Stagger the three feature reveals during the existing reading time. | Sharp welcome, then profile form |
| Main destination | Begin exit and entry together. Ease out opacity and a short directional horizontal slide over 260–300 ms. Lift content 9 px over 260 ms with a 40 ms secondary offset. | One interactive page at zero offset |
| Floating pill | Start on tap. Glide the indicator to its RTL target while morphing width over 280 ms. Independently reveal the label and interpolate icon color. | One selected destination with no residual scale |
| Secondary route | Use a directional slide and fade, reversed on return. Preserve system back behavior. | Stable heading and scroll position |
| Buttons and tiles | Compress to 0.95 on press and release in 150–180 ms. Apply a single light selection haptic on successful selection. | Full size, clear focus and selection |
| Routine | Crossfade icon/check and tint in 180–220 ms. Animate the percentage and bar independently for 260 ms. Update the next item concurrently. | All views read the same completed indices |
| Calendar | Ease day highlight and segment selection over 200–240 ms. Fade the matching list without replaying unrelated elements. | Correct day, period and reminders |
| Analysis | Reveal photo, points and sheet on overlapping tracks. Change the active dot, caption and metric in 180–240 ms. | Original pixels and overlay aligned |
| Scan and guide | Run the orbit independently of progress, questions and tip rotation. Ease to real progress in 240 ms. Fade tips and answers. Reveal each validated response section as it arrives. | Completion, cancellation or error stops the relevant animation |
| Lists and settings | Use route motion, short expansion, switch and chip feedback. Animate charts from their real baseline. | No continuous movement while reading |

### Asynchronous behavior and accessibility

- Each animation follows its owner’s lifecycle. Use frame tickers or implicit animations. Avoid queued page changes and timer-driven navigation. On rapid taps retarget from the current visual position. Keep only the latest destination interactive and exposed to accessibility. Dispose timers, clients and controllers.
- Never keep a network request, storage write, camera lock or inference alive for animation. Never advance a progress indicator on a cosmetic timer. Block duplicate operations while saving. Cancel the real operation first. Ignore stale callbacks after disposal or cancellation.
- With reduced motion, resolve movement, blur and stagger immediately. Stop decorative loops and automatic tip rotation. Keep manual tip changes, focus feedback, text, progress semantics and required onboarding reading time.
- Isolate artwork and blur. Rebuild only moving parts. Avoid decoding full photos on animation frames. Keep scrolling independent from feedback. No flashing, bouncing page edges, idle product drift or parallax applied to measured photos.

## Photo interaction and recovery

Keep the face stationary. Put the vertical selector at the start edge of the portrait, below the heading and above the sheet. Keep the area list 50 px wide at normal scale (44 px below a 365 px viewport) and expand the layer list to 96 px. Provide 44 px controls with readable labels, independent scrolling, and a clear selected surface. Switch the list between areas and layers in 190 ms without moving the page. Keep the original-photo button outside the selector.

Use amber for the forehead, cyan for image left, pink for image right, green for the nose and violet for the chin. These are location labels only. Show all measured regions together initially, reduce opacity outside a selected area and use a separate mark view for each pattern. Distinguish unavailable data from zero. Do not draw guessed points on an archived image.

Preserve the active page, date, metric, history selections and reading positions. Never replay a request or destructive choice after restart. Within three hours offer an explicit choice between keeping both scans and replacing the earlier one. Closing the dialog keeps both.

## Verification

Run formatting, Flutter analysis, tests and screenshot rendering in GitHub Actions only. Compare the three settled screens with the approved reference at 390 × 806, and check compact phones at 320 and 390 wide. Use the reference portrait and matching sample data only in fixtures. Check long names, larger type, reduced motion, rapid tab changes, calendar progress, back navigation, toggling marks, empty history, a cancelled scan and provider settings. Record visual differences honestly. A passing layout test alone cannot establish pixel equality.
