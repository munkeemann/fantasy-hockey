# When the host leaves (#552)

Written 26 Dec 2026. Prices were read that day on the pages linked; before tax.

## How it is today

One player's PC is the host: it runs the whole match, and the others see what it sends sixty times a second (`scripts/net/net.gd`).
Up to five more PCs can join, by Steam invite or by address.

| What happens | What the others notice today |
|---|---|
| A guest's line drops | a bot plays their skater after half a second; the game tries for 60 seconds and gives the same skater back (#529) |
| A guest leaves | a bot plays on |
| **The host leaves, or their PC crashes** | **the match is over for everybody:** "The host left the game" and the menu. After a crash the guests first try for 60 seconds. The score is gone. In a tournament the host still has the run |
| RANKED / UNRANKED | a party of up to three can gather. UNRANKED plays at once against bots; looking for other players is built but opens only with our own Steam ID (#553). RANKED says it isn't open |

Two more things follow from "one player runs it": that player has no delay and the others have some, and a host who changes their own game
can bend the match. Among friends neither matters much. In ranked both do.

## What we measured (no real network, on this PC)

| | Result | From |
|---|---|---|
| What the host sends each guest | about 600 bytes, 60 times a second: some 38 kB a second (0.3 Mbit) with the packets' wrapping | the net check's game logs, 26 Dec |
| A host with five guests | so about 190 kB a second (1.5 Mbit) upload: fine on most home lines | worked out |
| How heavy a match is without a picture | two matches of bots, 6 minutes of play, took 64 seconds: about a fifth of one processor core of this PC | `tools/selfplay.gd`, with other work running |

A slow rented processor and the sending come on top, so we count on **2 to 4 matches a core**, and half that until it is tried.

## The options

**Work:** small = a day or less with Claude, medium = several days, large = weeks, each with testing. **Running cost** is per month.

### A. As it is, with a kinder ending
When the host goes, guests stay on the ice picture with the score so far and the box score, a line saying what happened, and two buttons: MENU, and JOIN AGAIN if
the host comes back.
- **Players notice:** still over, but not thrown out. **Work:** small. **Cost:** none. **Cheating:** as today. **Risk:** very low.

### B. Somebody else takes over (host migration)
Every guest's PC already carries a copy of the match for drawing it. When the host goes, one of them becomes the host, and the rest connect to it.
- **Players notice:** a pause of some 5 to 10 seconds, then play goes on; a bot has the old host's skater.
- **Work:** large. The copy isn't the full match: what bots are thinking, waits, and the dice would have to be sent too, everyone must agree on who takes over
  and be able to reach them. By address that often fails (home routers); over Steam it should work.
- **Cost:** none. **Cheating:** as today, and one more moment to abuse. **Risk:** high: rare, hard-to-repeat bugs, and every new class would have to be kept right in it.
- **A smaller cousin (medium):** not mid-play but a *restart from the last faceoff*: score, clock and line-up are sent at each
  faceoff, and the new host begins from there. Most of the good for a fraction of the trouble.

### C. Computers we rent as host (dedicated servers)
The match runs on a rented machine without a player on it. The match code already runs without a picture, so this is possible.
- **Players notice:** nobody can end the match by leaving, and the delay is the same for both sides. Someone far from the server has more than today.
- **Work:** large: a server version, something that starts and stops matches, players reaching it, updates on both ends at once, watching over it.
- **Cheating:** much better: no player runs the match, and the server can refuse what isn't possible.
- **Risk:** it costs money each month and must be looked after; if it is down, that mode is down.
- **Cost:** see below.

### D. Steam's relay
Not an answer to the host leaving, but to connecting: players reach each other through Valve's network, without router settings, and don't see each other's
addresses ([networking](https://partner.steamgames.com/doc/features/multiplayer/networking)). We already use it for Steam invites. Valve also has a relay
for rented servers ([relay](https://partner.steamgames.com/doc/features/multiplayer/steamdatagramrelay)); no price is on that page, so ask.
- **Work:** none for friends; medium with C. **Cost:** none that we found.

### E. A neutral player as host
A ranked match is hosted by the PC of someone who isn't playing in it.
- **Players notice:** fair delay, but a stranger's PC decides. **Work:** medium to large. **Cost:** none.
- **Cheating:** better than today, worse than C. **Risk:** needs many people online and willing. A small game won't have them. Not recommended.

## What rented servers would cost

| Where | Price read | Kind |
|---|---|---|
| [Hetzner](https://www.hetzner.com/cloud/cost-optimized) CX23, Europe | 5.99 euro a month, 20 TB traffic; the page said "currently unavailable" | small, shared |
| [Hetzner](https://www.hetzner.com/cloud/regular-performance) CPX22 Europe / CPX11 US | 16.99 / from 17.99 euro a month; much less traffic included in the US | shared |
| [DigitalOcean](https://www.digitalocean.com/pricing/droplets) | $18 a month for 2 shared processors; $42 for 2 of our own | shared / own |
| [Edgegap](https://edgegap.com/pricing), made for games | $0.00115 a processor-minute and $0.10 a GB sent, only while a match runs | pay per match |

Worked out from the numbers above (our sums, not a quote): a full match with six guests sends about 0.8 GB an hour.

- **One small machine** (2 processors, $18 a month or so): perhaps 4 to 8 matches at once, 24 to 48 people playing at the same moment. One region.
- **Paid per match** (Edgegap, one processor each): about $0.07 for the processor and $0.08 for the traffic, **$0.15 an hour**. A thousand
  hours of matches a month: about $150. Nothing when nobody plays, and it can start near the players.
- Traffic matters as much as the machine: choose one with plenty included.

## Recommendation

**Casual (friends): A now, keep D, and think about B's smaller cousin only if players ask.** Friends rarely walk out on each other, and if
the host does, the evening is usually over anyway.

**Ranked: C, or no ranked.** A rank means little if the player who is losing can end the match, or runs it. So: *launch without ranked*, see how many play,
and then start with C on one rented machine in one region. Until then unranked matches between strangers could use a player as host, with A's ending
and a bot for the one who left, and count for nothing.

## One small step that is clearly safe

A alone: keep the last score and the box score on the screen when the host goes, instead of the bare message (`Game.net_lost`). It changes no rules, sends
nothing new and needs no new online version. Not built: it is described here so you can say yes.

## Decide

1. Build A? *Yes, before launch.*
2. Ranked at launch? *No. Then hide the RANKED button until it does something: today it says it isn't open and doesn't start (#553).*
3. If ranked later: how much a month is it worth? *Start with a ceiling of $25.*
4. Leaving a ranked match on purpose: a loss, a wait, or nothing? *A loss for the one who left; nobody else loses points. Decide when C is built.*
5. Which region first? *Where the two of you and your first testers are.*
