FROSTBREAK ON THE STEAM DECK  -  3v3 arcade fantasy hockey (an early build; the name is a working title)

This is the Linux version of the game: the Steam Deck runs it as it is. It doesn't need Proton or
anything else installed. The whole game is one file, Frostbreak.x86_64.

PUTTING IT ON THE DECK (once, about 10 minutes)
  1. Switch to Desktop Mode: press the Steam button, then Power, then Switch to Desktop.
     Steam + X brings up the on-screen keyboard whenever you need to type.
  2. Open the web browser and go to
         https://github.com/munkeemann/fantasy-hockey/releases
     Under the newest release, click Frostbreak-steamdeck-build-<number>.tar.gz. It lands in
     Downloads.
  3. Open Dolphin (the folder icon on the taskbar) and go to Downloads. Right-click the file and pick
     Extract > Extract archive here. You get a folder called Frostbreak. Move it somewhere it can
     stay, like your Home folder (drag it onto Home on the left and pick Move Here).
  4. Open the Frostbreak folder. Right-click Frostbreak.x86_64 > Properties > Permissions and make
     sure "Is executable" (or "Allow executing file as program") is ticked. It usually is already.
  5. Open Steam (the icon on the desktop). At the bottom left, click Add a Game > Add a Non-Steam
     Game. Click Browse, go to the Frostbreak folder, pick Frostbreak.x86_64 and click Open. Make
     sure its box is ticked, then click Add Selected Programs.
     (If Browse shows no file, set the file type at the bottom to All Files.)
     Its name and pictures: open the Deck's web browser at
         https://munkeemann.github.io/fantasy-hockey/play/
     and, near the bottom, press "Its pictures and name for Steam". Double-click the downloaded file and
     pick Execute (or Continue). Steam closes and comes back with Frostbreak dressed up. If the buttons then act
     differently, pick the Gamepad layout again (below).
  6. Double-click Return to Gaming Mode on the desktop.

SETTING UP THE CONTROLS (once)
  In Gaming Mode, Frostbreak is in the Library under Non-Steam. Before the first game:
  1. Open its page and press the controller icon to the right of the Play button.
  2. Pick the current layout at the top, then Templates, then Gamepad, and apply it.
  That makes the Deck's buttons reach the game like an Xbox controller, which is what Frostbreak
  reads. Nothing in the game needs the trackpads.
  Also leave Properties > Compatibility switched off: it's a Linux game and must not run in Proton.

UPDATING
  When a newer version is out, a board at the top right of the front menu says so: from PLAY press
  d-pad right or up to its UPDATE button, then A. The game downloads the new version and puts it in
  place (you can keep playing meanwhile). When the button says QUIT TO FINISH, press A, then press
  Play in Steam again: the new version starts. It replaces Frostbreak.x86_64 where it is, under the same name, so
  Steam's entry and your controller layout stay as they are, and so do your settings and match logs.
  - To look, the game asks the website it is kept on (GitHub) which version is the newest. It sends nothing about you,
    and without internet it says nothing and you play as usual.
  - If anything goes wrong, the game stays exactly as it was and says why. You can always do it
    by hand: steps 2 and 3 above, then move the new Frostbreak.x86_64 and README.txt into your
    Frostbreak folder, replacing the old ones (Steam's entry points at that file, so it stays).

PLAYING
  Press Play. The game fills the screen. Everything works with the Deck's buttons alone: in menus
  the d-pad or left stick moves, A picks, B goes back.
  Always start it from Steam (Gaming Mode is best). Double-clicked in Desktop Mode, the Deck's
  buttons act as a mouse and keyboard instead of a controller.
  - PLAY: on the join screen A joins. Then left / right picks and A goes on: your side, your spot,
    your class. The Menu button starts. Bots fill the places nobody took. One of the spots is the
    goal, which has buttons of its own: pause to see them.
  - PRACTICE: alone on the ice with the puck and both goalies, no clock, with drills.
  - More people: pair more controllers (Bluetooth, or USB through a dock). Each one that presses A
    on the join screen gets a skater and the screen splits. Or play online: HOST / JOIN on the
    front menu (Steam + X for the keyboard to type the host's address).
  - Quit: the Menu button pauses; leave from there, or the Steam button > Exit Game.

CONTROLS ON THE DECK
  skate             left stick
  aim / camera      right stick
  shoot             L2 (hold for power, let go: a tap is a snap shot, the top of the meter a slap)
  pass              A (hold; the puck goes the way the left stick points)
  sprint            R2
  body check        L1
  skate backwards   R1 (hold, without the puck)
  dangle            R1 with the puck (tap with the stick back / to a side / ahead; hold to shield)
  stick check       X (goes where you skate; with the puck: deke)
  hockey stop       B
  class ability     Y
  block             A (hold, without the puck: down on one knee)
  quick turn        R3 (click the right stick)
  pause             Menu button (three lines, right of the screen)
  scoreboard        View button (two squares, left of the screen; hold, in a match)
  puck back         View button (two squares, left of the screen; practice only)

  The game's own help shows Xbox names: LT / RT / LB / RB are L2 / R2 / L1 / R1 on the Deck,
  Start is the Menu button and Back is the View button.

  Shots go exactly where the crosshair is. Hold to fill the power meter and let go. Hold too long
  and the meter runs out: that's a fake, and the puck stays with you.

  If the game runs unevenly, press the ... button > Performance and set the frame rate limit to 30.

HELPING OUT
  The game keeps a log of every match on the Deck (nothing is sent anywhere). In Desktop Mode, open
  Dolphin, click in the address bar at the top and type
      ~/.local/share/godot/app_userdata/Frostbreak/sessions
  then Enter. Right-click the newest folder > Compress, and send the file over with what felt fun or
  off.

FOR THE CURIOUS
  Frostbreak.x86_64 is a 64-bit Linux (x86_64) program. It runs on other Linux PCs too, with any
  graphics card that does Vulkan. Settings and logs live in ~/.local/share/godot/app_userdata/Frostbreak.
