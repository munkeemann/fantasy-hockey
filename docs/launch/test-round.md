# Test round with people (#557)

What the automatic checks can't show. Do it together, about two hours. Write in the last column: "ok", or what you saw.

**Before:** the same newest version on both PCs (the number is on the front menu's update line or in `build.txt`). Settings, ONLINE, Steam
invites **on**, both PCs. Friends on Steam. Until we have our own ID, Steam says "Spacewar" and the friend's game must already be open.

Date: ____________  Version: ____________  Who: ____________

## A. Two PCs over Steam (30 min)

| # | Do this | Should happen | What did |
|---|---|---|---|
| A1 | PC 1: HOST, INVITE, pick the friend | the friend sees an invitation within a few seconds | |
| A2 | PC 2: take it | PC 1's join screen shows on PC 2, with both Steam names | |
| A3 | Same again, but take it from Steam's own friends list, then from the overlay (Shift+Tab) | the same | |
| A4 | Both pick a spot and a class, PC 1 STARTs | both in the match, your own name over your skater | |
| A5 | Play 3 minutes. PC 2: skate, stop, shoot | your skater answers at once; nothing jumps | |
| A6 | PC 2: pull the network cable (or turn Wi-Fi off) for 10 seconds | a bot takes over; you come back by yourself onto the same skater within a minute | |
| A7 | PC 2: close the game, start it, JOIN the friend's game | the same skater again | |
| A8 | Play to the end; PC 1 picks REMATCH | both go into a new match | |
| A9 | PC 1: leave in the middle of a match | PC 2 is told the host left, then the menu. Write how it *felt* (see [hosts.md](hosts.md)) | |
| A10 | PC 1: PLAY, RANKED or UNRANKED, invite; PC 2 joins | both characters in the party. UNRANKED says it plays against bots; READY and START: a match at once, both on one side. BACK TO THE PARTY after it. RANKED says it isn't open | |
| A11 | PC 1: TOURNAMENT, INVITE ONLINE. Play one match and the camp | PC 2 plays a teammate, sees the camp | |
| A12 | One of you on another network, such as a phone's hotspot | as A1 to A5; write how laggy | |
| A13 | If you can: a third PC, for 15 minutes | nobody jumps; the host's PC stays smooth | |

## B. Controllers with Steam running (30 min, one PC)

For each pad: start Steam first, then the game. Once with Steam invites **off**, once **on** (then restart the game).

| # | Do this | Should happen | Xbox | PlayStation | Switch Pro | Deck's own |
|---|---|---|---|---|---|---|
| B1 | Move through the menus, A, B | the lit button follows; one press is one step | | | | |
| B2 | Practice: both sticks, both triggers | skate, aim, shoot, sprint; the trigger fills the power meter | | | | |
| B3 | Every face button, LB, RB | each does what the screen says. On a Switch pad, is A where the game means it? | | | | |
| B4 | Do the button names on screen fit the pad? | the game says A B X Y, LB, RT. Is that clear on this pad? | | | | |
| B5 | Rumble | hits and goals buzz | | | | |
| B6 | Unplug it and plug it in again in a match | it works again | | | | |
| B7 | Two pads at once, split screen | each moves its own skater | | | | |
| B8 | B1 to B3 with Steam invites **on** | today the pad may do **nothing** (#536, known: Spacewar's layout). Write which pads do | | | | |

After we have our own Steam ID: do B again. B8 should then work, and the switch goes (#537).

## C. Steam Deck (30 min)

Install it as the Deck README says. In Steam's performance overlay (the "..." button) show the frame rate.

| # | Do this | Should happen | What did |
|---|---|---|---|
| C1 | Castle, 6 skaters, one person, 3 minutes | 60 frames. Steam's mark for "Verified" is 30 at 1280x800. Write the usual and the lowest | |
| C2 | The same in the tavern and in the elven galleries | the same; write the slowest arena | |
| C3 | A goal: replay, crowd, hats | no long stutter | |
| C4 | Two people, split screen | write the frame rate | |
| C5 | Read every menu at arm's length. SETTINGS, CREDITS, the compendium, the box score | all readable. Write the hardest one to read | |
| C6 | JOIN: type an address | with the game's own keypad, no keyboard needed | |
| C7 | 30 minutes of play | battery used, how hot, how loud | |
| C8 | Sleep in a match, wake it | the game goes on; online it finds its way back | |
| C9 | Hosting for a friend from the Deck | smooth on both | |

Valve's own list for the Deck: [steamdeck/compat](https://partner.steamgames.com/doc/steamdeck/compat) (read 26 Dec 2026). In short: everything
by pad, the right button pictures, no text smaller than 9 pixels at 1280x800 (12 or more is better), 30 frames a second.

## What the checks already show, without people

Run on 26 Dec 2026, on one PC, without a window:

- **Every menu with a gamepad alone** (`pad_check`): 121 checks, none failed, also at the Deck's 1280x800.
- **The whole game driven as a person would** (`flow_check`): 423 steps, none failed. Dropping and coming back is among them.
- **Two games on one PC** (`net_check`): the checks for joining, dropping for 11 seconds and coming back, names, rematches of a tournament and parties exist, on this PC's own
  line and with an invented 100 ms delay. That day the PC was too busy for a whole clean run (26 of 39 passed, the rest cut off): run it again on a quiet PC first. What the host sends: about 38 kB a second for each guest.
- **Text size at 1280x800** (`ui_shot`, every screen laid out): menus are 14 pixels or more, except small tags at 11. In a match most small words are 10 to
  13. **Below Valve's 9:** the shot's name (WRIST) with four on one screen, 8.8, and the developer overlay. Look at those in C5.
- **Off the edge at 1280x800:** the STOP HOSTING button on the join screen with four Steam people sticks out past the right edge by about 45 pixels. Look at it in A13.

## What they can't show

- Steam's real relay, invitations, the overlay and friends lists: the checks use a stand-in for Steam.
- Any frame rate: the checks run without a picture. This is the biggest unknown for the Deck.
- What a real pad sends with Steam running: the checks press the buttons in software.
- How it feels, sounds and reads.
