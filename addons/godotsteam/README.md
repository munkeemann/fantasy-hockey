# GodotSteam 4.24 (GDExtension)

The bridge between Godot and Steam, by GP Garcia, Chris Ridenour and contributors (MIT, `license.md`; Valve's Steamworks
library beside it is Valve's). From https://codeberg.org/godotsteam/godotsteam/releases/tag/v4.24-gde,
`godotsteam-4.24-gdextension-plugin-4.4.zip`,
sha256 `d4358888959a03f4df0c71aafbcdca8f34b8cb9d4522aa5c8454f0e9e3debbf7`.

Changed here: only the 64-bit Windows and Linux (Steam Deck) libraries are kept, `godotsteam.gdextension` lists just
those, and the editor add-on that looks for updates is left out. To update: put the new release's files for those two in
place and run `tools/steam_check.gd` (docs/manual/checks.md).

Only `scripts/net/steam_link.gd` talks to it.
