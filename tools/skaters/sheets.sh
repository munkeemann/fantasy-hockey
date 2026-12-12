#!/bin/sh
# Renders the skater sheets into docs/skaters/ (headless Godot exports each moment, background Blender renders it).
#   sh tools/skaters/sheets.sh [looks...]     (no looks: all eight, the stride strips and the goalie sheet)
cd "$(dirname "$0")/../.."
G="${GODOT:-C:/Users/maxja/OneDrive/Documents/Godot/Godot_v4.7.1-stable_win64_console.exe}"
B="${BLENDER:-E:/Blender/blender-5.2.2-windows-x64/blender.exe}"
TMP="${TMPDIR:-/tmp}/frostbreak_shots"
mkdir -p "$TMP" docs/skaters
shot() {      # name, scene_shot flags...
	name=$1; shift
	timeout 180 "$G" --headless --path . --script res://tools/skaters/scene_shot.gd -- "$TMP" --name="$name" "$@" | grep SHOT
	"$B" -b --factory-startup --python tools/skaters/render_shot.py -- "$TMP/$name.glb" "$TMP/$name.json" \
		"docs/skaters/$name.jpg" 2>&1 | grep -E "RENDERED|Error"
}
LOOKS="$*"
[ -z "$LOOKS" ] && LOOKS="realm_heavy realm_medium realm_light realm_goalie greenskins_heavy greenskins_medium greenskins_light greenskins_goalie"
for l in $LOOKS; do
	shot "poses_$l" --sheet=poses --look="$l"
done
if [ -z "$*" ]; then
	shot stride_side --sheet=stride --look=realm_medium --view=side
	shot stride_back --sheet=stride --look=realm_medium --view=back
	shot stride_goblin_back --sheet=stride --look=greenskins_light --view=back
	shot goalies --sheet=goalie
	shot poses_realm_medium_left_shot --sheet=poses --look=realm_medium --side=-1
fi
