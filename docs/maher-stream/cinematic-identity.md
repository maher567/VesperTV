# Maher Stream Pro — cinematic identity, preview

Two opt-in profile palettes are registered in Settings > Appearance > Theme color:
- Maher Cinema: midnight navy #080B14, rose #FF8098, lavender #B9A2FF.
- Maher OLED: pure black base, same accents, dark elevated surfaces.
- Existing profile defaults and IDs stay unchanged; the existing settings picker persists selections.
- Settings backdrop honors Deep Blue and the separate OLED override. No new animation or image dependency.

## Design checks
Selected opaque text color pair contrast calculated with WCAG relative luminance:
- #FF8098 / #080B14: 8.23:1
- #B9A2FF / #080B14: 9.06:1
- #30234F / #E2D8FF: 10.48:1
- #080B14 / #F8FAFC: 18.79:1
- #000000 / #F8FAFC: 20.07:1
- #2D374D / #B8C2D5: 6.64:1
- #2D374D / #FF8098: 4.98:1
- #2D374D / #B9A2FF: 5.48:1

Flutter tests are included, not executed in this change. Actual TV focus, mobile RTL, transparency, mixed media imagery, performance and accessibility must be checked on devices. These selected ratios are not whole-app accessibility certification.

## Brand asset
[Concept SVG](maher-mark.svg) is a new vector mark, not yet wired into the app or platform icons. No upstream logo is reused in it. Final name clearance, assets, identifiers, update feed, relay, GPL attribution and release tests remain release gates. No new service is deployed.

## Next implementation
Review home screen poster layouts and focus navigation before integrating the brand across platforms. Avoid replacing upstream native identifiers piecemeal.
