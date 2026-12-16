# The Fighter (medium)

**Planned, ticket 176**: the Shaman takes the Fighter's place in the list of classes (the owner: "let's replace fighter
with shaman too, i'll handle him later"). It is waiting for the owner's design. The Fighter as a class of his own
(ticket 124) is dropped; his body stays, as the Realm's Sniper, hidden since ticket 242 (nobody can pick it). What follows is the old plan for him.
[All classes](README.md)

## The owner's words

> "medium will be fighter, monk, and ranger." (ticket 82)

> "make new tickets to complete every class other than Barbarian. each one will need concept art for the new hockey
> stick and any magic/arrows/etc." (ticket 124)

## Weight

Medium (size 1). He was the Sniper (`Skater.ROLES["medium"]`, hidden since ticket 242): the hardest shot.

| Top / sprint | Push | Turn | Weight | Hardest shot | Stamina | Size |
|---|---|---|---|---|---|---|
| 10.0 / 12.5 m/s | 11.5 m/s/s | 2.8 | 1.0 | 38 m/s | 1.2 (about 4 s of sprint) | 1 |

## Bodies per faction

| The Realm | The Greenskins |
|---|---|
| the fighter (`realm_medium`, hidden) | the old Sniper there is the orc (`greenskins_medium`); whether he is the Greenskins' Fighter is the owner's call |

## The stick

Today the built wooden stick with team-coloured tape. Ticket 124 asks for concept art of his own stick first (paid:
confirm with the owner), then a Meshy model.

## Active (Y)

Nothing on Y today. **Suggestion, not decided** (Claude's, section 12 and ticket 124): second wind, his stamina
refilled at once.

## Passive

**Suggestion, not decided** (Claude's): shield arm, a hit from the same weight or lighter only makes him stumble.

Also from section 12 ("The moves the Dash took", Claude's thoughts): the old hip check could suit a heavier class's
active; the old Sniper dash (a quarter-second burst to 1.25 times top speed) could come back as a medium's move.

## How bots use it

Not designed yet. The Sniper bot played without a class ability.

## Effect and sound

Not designed yet.

## Counters: what beats it

Not designed yet.

## Tickets

- Ticket 82: the weights and classes.
- Ticket 86: the Dash he lost.
- Ticket 124: the class (dropped).
- Ticket 176: the Shaman, in his place.

## Open questions

- The active and the passive.
- The Greenskins' body.
- Ticket 90: the all-Sniper team is the weakest in bot matches, and bots never used his old Dash. A class ability could
  change that.
