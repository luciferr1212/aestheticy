# READ FIRST: how to use docs/design (handoff to Antigravity)

Copy of docs/design/READ_FIRST.md.

## Precedence (strongest first)
0. decisions/ui-final-decisions.md and ui-v2-backend-work.md (owner decisions)
1. Existing code, AppStrings and docs/UI_V2_AUDIT.md: behaviour, content, strings
2. aestheticy-tokens.json: colour roles, fonts, type scale, spacing, radius, elevation, glass, motion
3. Board .dc.html (source code only): layout numbers that are not tokens
4. Spec stage6-*.md: structure and state list (board wins on numbers)
5. rules/aestheticy-design-rules.md: tie-breakers only
6. stage6-00 index: CURRENT vs OLD boards
7. PNG: visual intent only

## Hard rules
- Board colour must map to a token role; if none, write NOT FOUND, never hardcode.
- Non-token sizes become named constants in the component file.
- Spec lines marked "mine", "proposal", "not drawn", "unknown" are not requirements.
- Design never decides behaviour or copy.
- 5 themes work through tokens; Full screen is fixed.
- Do not read old phase notes, release plan or ideas backlog.

## Folder layout in the repo
docs/design/: READ_FIRST.md, aestheticy-tokens.json, decisions/, rules/, specs/, boards/ (CURRENT only), png/ (1:1, same name as the board)

## Not handed to Antigravity
ui-phase-brief, ui-phase-decisions, ui-identity-decisions, ui-theme-rtl-eq-decisions, ui-inventory-vs-design, release-plan, ideas-backlog, OLD boards, stage6-06 sections 4/5/6/9. stage6-01 (shader) only in the Full screen prompt.
