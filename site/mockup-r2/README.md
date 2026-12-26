# Warang website mockup, round 2

This folder holds round 2 of the Warang promotional home page.
It is a mockup, not the final site.
The canvas version is at https://claude.ai/artifact/DteoVUhhx8AjYgQ5gP3bWS (page "Round 2 (English)").

## Open it

`index.html` is a plain static page with no build step and no dependencies.
Open it in a browser, or serve the folder:

```sh
cd site/mockup-r2
python -m http.server 8000
# then open http://localhost:8000
```

Add `?theme=dark` or `?theme=light` to the address to force a theme.
Without it, the page follows the system setting.

## Contents

- `index.html`: the page. Styles are inline in the head, and the logic is one small script at the end of the body.
- `assets/`: 61 WebP images (logo lockups, Gala poses, the hero map, 3 snaps, 2 app screens, and the 12 stamp kinds at 4 levels each).
- `design/`: the Design canvas sources (`Home2.dc.html` and the 2 phone frames). They need the Claude Design runtime, so use them only as a reference.
- `tools/make_map.py`: the script that made `map-light.webp` and `map-dark.webp` from OpenStreetMap zoom 12 tiles (x 3434-3441, y 1909-1915). The tiles are not in this folder.

## What moves

- Hero: snaps fly in, become pins, a dashed trail draws, and a "New stamp: Nature" sticker pops. The loop is 12 s and uses only CSS. The map layers move a little with the pointer.
- How it works, step 3: the cafe stamp goes through levels 1 to 4.
- Stamps: pick a kind and a level. The level changes by itself every 2.2 s until the visitor picks one. Level 4 gets a gold shine.
- Privacy: the 3 snaps fan out on hover.
- Gala: tap to change the pose and the speech line.
- Sections rise in on scroll where the browser supports `animation-timeline: view()`.
- With `prefers-reduced-motion: reduce`, all animation stops and the page shows the end state.

## Rules the copy follows

- All copy is in English. Only "Trip mo, pin mo." (tagline), "Mapa ng lakad mo." (descriptor) and "Tara, gala!" (sign-off) stay in Filipino.
- No Google Play button, no "download" and no launch date. Every call to action goes to the Warang Facebook group (closed test).
- Never say "offline map". Only place search and saved moments work with no signal.
- Do not mention photo sharing from the app.
- Keep "© OpenStreetMap contributors" on the hero map and in the footer.

## Still open

- "Is it free?" in the FAQ says `[Len to confirm.]`.
- The Facebook group link is a placeholder (`#join`).
- The contact email in the footer is a placeholder (`[CONTACT EMAIL]`).
- The privacy policy link (`#privacy-policy`) has no page yet. Confirm every network call the app makes before you write the policy.
- The app screens in steps 1 and 2 (`assets/phone-capture.webp`, `assets/phone-map.webp`) are from Nov 30 and will change after the UI work.
- The snaps are brand postcard art, not real photos.
