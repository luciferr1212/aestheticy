# Stage 6, part 1: Full screen shader spec and Flutter test prompt

Source of truth for every number: `aestheticy-tokens.json` (`ambient.*`). This file explains how to use them. Status: **the GLSL was never compiled on a real GPU in the design lab (only a CPU fallback was rendered). The test in section 5 is built by Antigravity, compiled to an exe by GitHub Actions, run by the owner on his own machine, and its result file is sent back before anyone builds on this shader.** Antigravity cannot run a GPU or test on hardware, so it only writes code and CI.

## 1. Pipeline (per frame)
1. Palette: take 6 to 8 colours from the cover (OKLCH, lightness .30 to .78, chroma <= .14, hue distance >= 18 deg, drop chroma < .03 unless the cover is neutral).
2. **Neutral cover bias:** t = clamp(1 - C/0.04, 0, 1); in Oklab add 0.05*t at hue 62 deg to (a, b); then clamp L and C. White, grey and black covers become rich warm tones, never flat grey.
3. Upload 7 blob colours (Oklab) + positions as uniforms. Blobs orbit: period 38 to 70 s, radius 0.14 to 0.31 of the short side.
4. Fragment shader, three depth layers (far, mid, near), all mixed in Oklab, converted to sRGB at the end:
   - **Far:** full base field. 7 gaussian blobs, weight exp(-d^2 * 2.6 / (2 sigma^2)), sigma .30 to .45. Ground weight .13 at L .25. Domain warp 1: amp .10, freq (3.1, 2.6), rate (.22, .19). Warp 2: amp .055, freq (6.2, 5.4), rate (.31, .27).
   - **Mid:** mirrored colour order, mask smoothstep(.34, .60), edge shadow .07, rim light .018, mix .8.
   - **Near:** time x 1.15, mask smoothstep(.42, .64), shadow .09, rim .022, mix .7.
5. Post: sheen (slow lightness ripple) amplitude L .026; dim .84; chroma boost 1.1; vignette edges to black 34%; 1/255 static hash dither.
6. Render at scale .67 and upscale. Default speed factor 1.5 (user setting Motion Full), 0 for Reduced/Off.
7. Track change: interpolate the 7 blob colours in Oklab with the inOut curve (0.4, 0, 0.2, 1) over 1000 ms. Never alpha-blend two frames.

## 2. Lyrics scrim and contrast
- Right half darken .32, lightness multiplier .75, default scrim .65 (max alpha about .21 over the field).
- Active line must be >= 4.5:1 against the worst blob under the lyrics column. Verified on 6 sample covers (worst case 4.76 to 9.43 white-on-field).
- Inactive lines: opacity .45 then .24, scale .94, blur 1.2 to 2.4 px.

## 3. Lyrics motion
Font 32/42, weight 800, gap 28 between lyrics, wrapped lines count as one lyric. Scroll 1150 ms (standard curve), fade 850 ms, stagger 65 ms per line below (max 4 lines). Active line is centred as a block. Reduced: opacity only, 140 ms.

## 4. Layout (1440 x 900 reference)
Cover 440 at left column, lyrics 560 at right column, 2 px progress hairline on the bottom edge, no other chrome. RTL: columns swap, hairline and seek stay LTR. Fixed in every theme.

## 5. Flutter test prompt for Antigravity (paste as is)
> You cannot run a GPU or test on hardware, so do not try. Write code and CI only.
>
> **Deliverable:** a separate, minimal Flutter Windows desktop project (its own repo or folder, not part of the player) plus a GitHub Actions workflow that runs `flutter build windows --release` and uploads the exe folder as an artifact (zip). Nothing else in the project.
>
> **What the app does:** one full-window `FragmentProgram` (load with `FragmentProgram.fromAsset`, draw with `program.fragmentShader()` and `setFloat`) running the Aestheticy Full screen field: 7 Oklab gaussian blobs, two domain warps, three depth layers (far, mid, near), sheen, static dither. Parameters exactly as in `aestheticy-tokens.json` under `ambient.shader` and section 1 of this file.
>
> **Uniforms:** resolution (2 floats), time, speed, and the 7 blob colours as **seven separate `vec3` uniforms** (`uC0` to `uC6`) and 7 positions as seven separate `vec2` uniforms (`uP0` to `uP6`). Do **not** use arrays: Flutter's runtime-effect GLSL may not support them. The test must confirm this (see report file).
>
> **Render scale:** default 0.67 (draw into a lower-resolution layer and scale up), switchable at runtime between 1.0, 0.67 and 0.5 with keys 1, 2, 3.
>
> **Measurement:** collect frame build and raster times for 10 seconds after a 2 second warm-up and write a plain text file `shader_test_result.txt` next to the exe (and show the same text on screen when the run ends, with a Copy button). Contents:
> - date, Windows version, GPU name if available from the platform, window size, render scale
> - **compile ok or not** (catch the exception from `fromAsset` and print its message in full)
> - **renderer: Skia or Impeller** (read it from the engine/flags at runtime if possible; otherwise print the build flag used and say so)
> - uniform test: ok or failure message for the seven-`vec3` layout
> - p50, p95, p99 and max frame time in ms; count of frames over 16.7 ms and over 33 ms; first-2-seconds jank count (before warm-up cut)
> - repeat the block for each render scale (1.0, 0.67, 0.5): the app runs the three in sequence automatically, 10 s each
> - any warnings or errors printed by Flutter during the run
> - a line "banding: not measured, check by eye"
>
> **Fallback screen (key F):** pre-blurred static blobs (`ImageFiltered` blur 110, 7 `DecoratedBox` circles with the same colours) that cross-fade over 1000 ms when pressing Space (new colours). Include its frame-time block in the same result file.
>
> **Pass criteria (for the owner to judge, not for you):** compile ok, p95 under 12 ms at 1920x1080 on his machine, no errors. If it fails, say which layer to drop first (near, then mid) and do not change any parameters yourself.
>
> Keep the code small and commented. Add a README with the three commands: build, run, where the result file ends up.

## 6. Open items
- Owner runs the exe on his own machine and sends `shader_test_result.txt` back. Real GPU result is unknown until then. Do not tune numbers in the design lab; tune in Flutter and report back so tokens.json is updated.
