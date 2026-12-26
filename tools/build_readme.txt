FROSTBREAK  -  3v3 arcade fantasy hockey (an early build; the name is a working title)

HOW TO START
  If you used Frostbreak-Setup.exe: press the Frostbreak icon on your desktop or in the Start menu.

  If you have this folder from a .zip file instead:
  1. Put the whole folder somewhere of yours (the Desktop or Documents is fine). Keep the files together.
  2. Double-click Frostbreak.exe.
  3. Windows may show a blue box, "Windows protected your PC", because the game isn't signed.
     If you trust where you got it, press "More info", then "Run anyway".
  Easier: the installer, from https://munkeemann.github.io/fantasy-hockey/play/

NEW VERSIONS
  The game looks for a newer version by itself. When there is one, the front menu says so: press
  UPDATE (on a gamepad: d-pad right or up from PLAY, then A). The game downloads it, puts it in place of
  this one and starts again. Your settings and match logs stay as they are.
  - To look, the game asks the website it is kept on (GitHub) which version is the newest. It
    sends nothing about you, and without internet it says nothing and you play as usual.
  - While it downloads you can keep playing; it starts again when you're back on the front menu.
  - If anything goes wrong, the game stays as it was and says why. You can always get the newest
    installer from https://munkeemann.github.io/fantasy-hockey/play/ and run it: it goes over the
    old version.

PLAYING ONLINE
  You and your friends need the same version, so update first.
  With Steam running: both turn on "Steam invites" in Settings, under ONLINE. (It starts off, as it
  can stop a gamepad working in the game.) One of you presses HOST, then INVITE, and picks a friend. The friend, with
  Frostbreak open, takes the invitation or finds the game under JOIN. (Steam calls the game
  "Spacewar" for now.)
  Without Steam: over the internet you both need Tailscale, a free program that links your PCs (it has its own sign-in). One of you presses
  HOST and reads the address out; the others press JOIN, type it in and press CONNECT. The friend
  who sent you the game can walk you through it the first time.

REMOVING IT
  If you used the installer: Windows Settings > Apps > Installed apps > Frostbreak > Uninstall.
  From a .zip: delete this folder. Either way your settings and match logs stay in
    %APPDATA%\Godot\app_userdata\Frostbreak
  (paste that line into the File Explorer address bar). Delete that folder too if you like.

PLAYING
  - PLAY, then BOTS: the keyboard + mouse and every gamepad that joins play one skater each (the screen
    splits); bots fill the rest. On the join screen Space / A joins. Then left / right picks and
    Space / A goes on: your side, your spot, your class. Enter / Start starts the game.
    Q / E (LB / RB) steps through the bots, left / right changes their class.
    One of the spots is the goal. It has buttons of its own: pause (Esc / Start) to see them.
  - PRACTICE: alone on the ice with the puck and both goalies, no clock.
  - Eight classes, each with its own fantasy move on Y / V: the Barbarian and the Paladin (heavy:
    slow, hit hard, hard to knock down), the Ranger, the Druid and the Monk (medium), the Rogue,
    the Sorcerer and the Cleric (light: fast, the longest stick check). Bots play the Barbarian,
    the Ranger and the Rogue unless you change their cards.
  - F11 or Alt+Enter toggles full screen. Esc / Start pauses.

CONTROLS          Keyboard + mouse          Gamepad
  skate           WASD                      left stick
  aim / camera    mouse                     right stick
  shoot           left mouse or Q (hold)    LT (hold)
  pass            Space (hold)              A (hold)
  block           Space (hold)              A (hold; without the puck: down on one knee)
  sprint          Shift                     RT
  body check      E                         LB
  stick check     right mouse               X (goes where you skate; with the puck: deke)
  hockey stop     Ctrl or C                 B
  skate backwards Z or mouse back button (hold) RB (hold; without the puck)
  dangle          Z or mouse back button        RB (with the puck: tap with the stick back / to a side / ahead; hold to shield)
  class ability   V                         Y
  puck cam        F                         L3 (turn on "Puck cam on L3" in Settings)
  pause           Esc                       Start
  scoreboard      Tab (hold)                Back (hold; in a match)
  puck back       G                         Back (practice only)

  Shots go exactly where the crosshair is. Hold to fill the power meter and let go. Hold too
  long and the meter runs out: that's a fake, and the puck stays with you. Passes go along
  the ice the way the left stick points from your skater (up is straight ahead, right its
  right), straight ahead with the stick centred; hold to pass harder.

HELPING OUT
  The game keeps a log of every match you play on your PC (nothing is sent anywhere):
    %APPDATA%\Godot\app_userdata\Frostbreak\sessions
  Paste that line into the File Explorer address bar to open it. Zip the newest folder and
  send it over with what felt fun or off.
