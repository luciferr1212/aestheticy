# READ FIRST: how to use docs/design

This folder is the design handoff for the new UI (lib/ui_v2). Read this file before any prompt that touches UI. Read only the spec, board and PNG that your prompt names.

## Precedence (strongest first). When two sources disagree, the higher one wins.
0. `decisions/ui-final-decisions.md` and `decisions/ui-v2-backend-work.md` (owner decisions).
1. The existing code, `AppStrings` and `docs/UI_V2_AUDIT.md`: behaviour, content, ordering and every user-visible string.
2. `aestheticy-tokens.json`: every colour role, font, type scale, spacing, radius, elevation, glass and motion value.
3. The board (`boards/*.dc.html`): layout numbers that are not tokens (sizes, paddings, grid columns, row heights). Read them from the HTML/CSS/JS source only.
4. The spec (`specs/stage6-*.md`): structure and the list of states. Its numbers were copied from the boards; if a spec number and the board differ, the board wins.
5. `rules/aestheticy-design-rules.md`: principles used only to break ties (arrow cursor, strict symmetry, RTL mirroring, 4 px grid, no web patterns).
6. `specs/stage6-00-index-and-rules.md`: which board is CURRENT and which is OLD. Never build from an OLD board.
7. `png/*.png`: visual intent only. A PNG never decides a number.

## Hard rules
- A colour found in a board must map to a token role in aestheticy-tokens.json (for example #221D19 = surface1, white at 8 % = border.default). If no role exists, write NOT FOUND in the report. Never hardcode a colour or alpha in widget code.
- A size that is not a token is allowed, but it becomes a named constant in the component file, not a magic number in build().
- Any line in a spec marked "mine", "proposal", "not drawn" or "unknown" is NOT a requirement. Keep the code's existing behaviour and strings and restyle only.
- Design never decides behaviour or copy. If something is neither drawn nor in the code, it is not built in 1.0.
- All five themes (default, dark, light, song, vivid) must work through tokens. Full screen is fixed and ignores the theme.
- Do not read sources that are not listed here (old phase notes, release plan, ideas backlog).

## Board status values
- CURRENT: build from it.
- REFERENCE: use only for the one view it uniquely shows. Today: `AlbumsList.dc.html` (the Albums LIST view rows) and `Playlists.dc.html` (the Playlists SQUARE grid). Toolbar, chips, sort and menus follow `AlbumsWide.dc.html` and `PlaylistsWide.dc.html`.
- Not in this folder (removed): Stats, SmartPlaylists, Sheet, States, FullScreen. Full screen = `Motion.dc.html` (visual base) + `FullScreenStates.dc.html` (chrome and 6 states; spec v0.3.1) + specs/stage6-09.
- `Motion.dc.html` is a motion lab (sliders), not a finished screen: take background, cover and lyric styling from it, never its slider controls.

## Layout of this folder
- `aestheticy-tokens.json`: design tokens (single source for generated Dart).
- `decisions/`: owner decisions.
- `rules/`: design rules.
- `specs/`: stage6-00 .. stage6-15 (stage6-01 is the shader spec, used only by the Full screen prompt).
- `boards/`: CURRENT .dc.html boards only.
- `png/`: 1:1 screenshots of boards, same file name as the board.
