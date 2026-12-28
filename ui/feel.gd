extends RefCounted
## What the player chose that anything drawn may want to know, without knowing the settings.
## ui/apply.gd writes these.

static var shake := 1.0 ## Times any screen shake, 0 for none.
static var calm := false ## Reduce flashes: no sudden bright fills.
static var vibration := true ## Whether a pad may shake in the hand.
