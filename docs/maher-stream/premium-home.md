# Premium Home Experience — first integration

This change extends the existing HomeScreen rather than replacing its mature player, source handling, focus nodes or row ordering.

- Cinema/OLED palettes: themed Home background, card surface and section headers; existing profiles keep their current selection.
- Section headers: directional leading accent, visible item counts when room permits, semantic headings, ellipsis and compact layout.
- Physical D-pad row arrows now follow the list's RTL/LTR visual order and clamp at edges. Hero alignment and artwork scrim mirror without flipping the artwork itself.
- Reduced motion: disable hero/card artwork transitions and card zoom/glow when the system requests it. Existing mini-player, spotlight and other animations are not fully audited.
- Sports status text uses existing localization; no change to source permissions or the hide-scores behavior in card helpers.

Tests cover arrow order and section widths. They were added but not executed here. Verify full TV/phone focus, profile and spotlight controls, Arabic layouts, playback, reduced motion and performance on real devices before merge. This is not a full home redesign or a new sports dashboard.
