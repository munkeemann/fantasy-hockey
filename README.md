# Frostbreak (working title)

**Just want to play? Everything you need is on one page: https://munkeemann.github.io/fantasy-hockey/play/**

3v3 arcade fantasy hockey: skaters from the Spoken Realms models (orcs, goblins, barbarians, rogues ...), a hockey
rink, AI goalies (or you in goal), Slampipe's shooting (LT power, right stick aim). Godot 4.7.1. From a copy of this repo:
double-click `play.bat`.

- New here? Read `CLAUDE.md` first: how this game is made with Claude, how to run and check it, where things are.
- How the game plays, with pictures, diagrams and the skaters in 3D: https://munkeemann.github.io/fantasy-hockey/, or double-click `docs/design/index.html` (it reads
  `docs/GAME_DESIGN.md` and `docs/classes/` each time it opens). Open it with `design.bat` (needs Python 3) and the
  sounds you pick there play in your game.
- Design: `docs/DESIGN.md`. How the parts talk: `docs/CONTRACTS.md`.
- Sim (pure GDScript, headless): `scripts/sim/`. Views: `scripts/view/`. Tools and checks: `tools/`, `tests/`.

**For players, about your privacy:** the first time you start a version that can send them, the game asks whether to
send match logs to the developers to help balance the game. Only if you say yes, after each match it sends what you
pressed and what happened in that match (positions, shots, passes, the score, your settings), with the game's version
and a random number made for your install. Never your name, your PC's name, your files or where they are. Off until you
answer; change it any time in Settings, "Share match logs" (turning it off also deletes any not yet sent).

## Playing online

One PC hosts and runs the match; the others join it. Every PC can still have several people on it (split screen).

- **With Steam** (running, and you are friends there): first turn on "Steam invites" in Settings, ONLINE, on both PCs. It is off
  because Steam may stop a gamepad working in the game while it is on (turn it off and restart the game to get it back). The host picks PLAY, HOST FOR FRIENDS, then INVITE and picks a friend; the friend takes
  the invitation, or finds the game under JOIN A FRIEND. No addresses, no ports, nothing to set up. Everybody shows by their Steam name.
  The friend's Frostbreak has to be open already. Until the game has its own page on Steam, Steam says you are playing
  "Spacewar", its test game. Friends without Steam can join the same game by address, as below.
- **Host:** front menu, PLAY, HOST FOR FRIENDS. The join screen shows your addresses (Tailscale first, then the home network) and the
  port: read one out to whoever joins. Join and pick a side, a spot and a class as usual; people on other PCs do theirs from their own PCs. Press
  START when everyone is ready; bots fill the empty places.
- **Join:** front menu, JOIN A FRIEND. Type the host's address (keyboard, or the on-screen keypad with a gamepad), check the
  port, CONNECT. Recent hosts are one press away. You then see the host's join screen: join with Space / A, then pick a side, a spot and a class.
  Only the host starts.
- **A tournament together:** the host opens PLAY, LORDS' TOURNAMENT and, on the bracket, INVITE ONLINE; the addresses show under the
  title. Up to two friends JOIN as above and play the host's two teammates, through every round. Everyone sees the bracket
  and the campfire; a friend can buy the one teammate card a night when it is for their own skater, out of the shared
  gold. The host starts the matches and keeps the run; a bot plays for a friend who leaves.
- **Over the internet without Steam:** both install Tailscale (free) and use the host's 100.x.x.x address. Without Tailscale the
  host forwards UDP port 7777 on their router. At home, use the home-network address (192.168.x.x).
- Everyone needs the same version. A game with other rules is turned away with a message saying whose is older: press UPDATE
  on that one's front menu (from a copy of this repo: pull, then start it again), and join again.
- PLAYERS (on the join screen, in the party, in a match's pause menu and on JOIN) lists who is on the other PCs. The host can remove
  somebody; anybody can block a person who came through Steam. The list of blocked people stays on your PC.
- If your PC goes quiet or leaves, a bot plays your skater. If your connection drops, the game tries to get you back in for
  a minute, and you get the same skater. You also get it back if you leave a match, or restart the game, and join again.
  If the host leaves, everyone goes back to the menu.
- With a gamepad in use, a second player joins on the keyboard by pressing Space twice.
  Settings, Online port changes the port (the same on both PCs).
- The first time you host, Windows may ask whether the game may use the network: allow private networks.
