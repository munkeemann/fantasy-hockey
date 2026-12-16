# Frostbreak (working title)

3v3 arcade fantasy hockey: skaters from the Spoken Realms models (orcs, goblins, barbarians, rogues ...), a hockey
rink, bot goalies, Slampipe's shooting (LT power, right stick aim). Godot 4.7.1. Double-click `play.bat`.

- New here? Read `CLAUDE.md` first: how this game is made with Claude, how to run and check it, where things are.
- How the game plays, with pictures, diagrams and the skaters in 3D: double-click `docs/design/index.html` (it reads
  `docs/GAME_DESIGN.md` and `docs/classes/` each time it opens). Open it with `design.bat` (needs Python 3) and the
  sounds you pick there play in your game.
- Design: `docs/DESIGN.md`. How the parts talk: `docs/CONTRACTS.md`.
- Sim (pure GDScript, headless): `scripts/sim/`. Views: `scripts/view/`. Tools and checks: `tools/`, `tests/`.

## Playing online

One PC hosts and runs the match; the others join it. Every PC can still have several people on it (split screen).

- **Host:** front menu, HOST. The join screen shows your addresses (Tailscale first, then the home network) and the
  port: read one out to whoever joins. Join and pick a side, a spot and a class as usual; people on other PCs do theirs from their own PCs. Press
  START when everyone is ready; bots fill the empty places.
- **Join:** front menu, JOIN. Type the host's address (keyboard, or the on-screen keypad with a gamepad), check the
  port, CONNECT. Recent hosts are one press away. You then see the host's join screen: join with Space / A, then pick a side, a spot and a class.
  Only the host starts.
- **Over the internet:** both install Tailscale (free) and use the host's 100.x.x.x address. Without Tailscale the
  host forwards UDP port 7777 on their router. At home, use the home-network address (192.168.x.x).
- Both PCs need the same build; a different one is turned away with a message saying which each has.
- If your PC goes quiet or leaves, a bot plays your skater. If the host leaves, everyone goes back to the menu.
  Settings, Online port changes the port (the same on both PCs).
- The first time you host, Windows may ask whether the game may use the network: allow private networks.
