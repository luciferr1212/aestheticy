`lib/ui_v2/` holds the parallel next-generation UI views, shell, and components built alongside `lib/ui/`.
Design tokens (colors, typography, spacing, radii, and motion) come from `docs/design/aestheticy-tokens.json`.
No business logic lives here; state, storage, and audio mutations belong in controllers and services under `lib/features/`, `lib/audio/`, and `lib/library/`.
