/// Marker interface for controls that consume bare Space/Enter shortcuts.
library;

import 'package:flutter/widgets.dart';

/// Marker mixed into or implemented by interactive controls (such as
/// `GlassIconButton`, `GlassPillButton`, and future `ui_v2` buttons) that
/// handle bare `Space` or `Enter` activations when focused.
///
/// `GlobalPlaybackKeysHandler` checks for this marker instead of concrete
/// button widget types so global play/pause never double-fires on custom buttons.
mixin ShortcutSensitiveControl on Widget {}
