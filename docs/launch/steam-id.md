# Getting our own Steam ID (#560)

All from Steam's public pages, read 26 Dec 2026. Rules change: open the link before each step. This isn't tax or legal advice.
Nothing here has been started; only you two can do it.

## In short

- **Cost:** $100 (US) for the game, once. Not refunded; Valve pays it back after the game has made $1,000
  ([fee](https://partner.steamgames.com/doc/gettingstarted/appfee)).
- **Shortest time from paying to selling:** 21 days, plus up to about a month before that for the papers. Count on **two months**.
- **What the game needs first is only the ID**, which you have as soon as the papers are through and the fee is paid. Real Steam
  invites (#537) don't have to wait for the store page.

## First, decide: whose account?

The account's legal name must match the tax papers and the bank account
([signing up](https://partner.steamgames.com/doc/gettingstarted/onboarding)). Valve pays that one name, and that person or company owes the tax and signs for
what is in the game.

| | Good | Less good |
|---|---|---|
| One of you, as a person | free, quick | the money and the responsibility are one person's; the other relies on an agreement |
| A company you share | both named, clean split | costs money and time to set up, yearly paperwork |

*Recommendation:* one of you as a person, with a one-page written agreement between you (shares, who decides, what if one stops), if
you expect small sums; a company if you mean to earn from it. Ask someone who knows **before** signing up, because moving a game
to another account later is a request to Valve. We didn't find how long that takes.

Whoever it is, give the other an admin login: people are invited by email, and an admin approves them within 7 days. A few rights
(bank, tax, contracts, moving a game) stay with whoever has "Actual Authority", which only Valve grants
([users](https://partner.steamgames.com/doc/gettingstarted/managing_users)). Use a Steam account you will keep, with Steam Guard on.

## The steps

| # | Step | Waiting |
|---|---|---|
| 1 | Be sure of every license. Signing says you have the rights to what is in the game | yours |
| 2 | Sign up as a Steamworks partner: legal name, address, then the secrecy agreement and the distribution agreement. Read them | an hour |
| 3 | Pay the $100. Only an admin can, and not from a Steam wallet. The 21 days start here | none |
| 4 | Bank details, tax interview, identity (a photo of you holding an ID may be asked: [documents](https://partner.steamgames.com/doc/gettingstarted/documents)) | the tax check can take up to 30 days |
| 5 | Make the app: **the App ID exists from here.** Do #537 | none |
| 6 | Fill in the store page ([store-page.md](store-page.md)) and the content questions, send it for review | usually 3 to 5 working days; send it at least 7 before you want it up |
| 7 | "Coming soon" goes public. It must be up at least **two weeks** before release; longer is better, it gathers wishlists | 2 weeks or more |
| 8 | Upload a build with controllers, Windows and Linux both working, send it for review | the same 3 to 5 working days |
| 9 | Release: at least 21 days after step 3 and two weeks after step 7 | |

Sources: [signing up](https://partner.steamgames.com/doc/gettingstarted/onboarding),
[coming soon](https://partner.steamgames.com/doc/store/coming_soon), [review](https://partner.steamgames.com/doc/store/review_process),
[release](https://partner.steamgames.com/doc/store/releasing).

## What to set on the partner site

| Setting | For Frostbreak |
|---|---|
| **App ID** | replaces 480 (Spacewar) in `scripts/net/steam_link.gd`; then invites can start a closed game |
| **Depots** | two: Windows and Linux/Steam Deck ([depots](https://partner.steamgames.com/doc/store/application/depots)). Uploads go through Valve's own tool ([uploading](https://partner.steamgames.com/doc/sdk/uploading)) and could join our release workflow, with a separate login that can only upload |
| **Steam Input** | the plain Gamepad template, so Steam leaves the pad's buttons alone ([controllers](https://partner.steamgames.com/doc/features/steam_controller/getting_started_for_devs)). This is what makes the "Steam invites" switch unnecessary |
| **Lobbies** | nothing to turn on that we found: the game's friends-only lobbies and UNRANKED's search (#553) use lobbies as they are ([lobbies](https://partner.steamgames.com/doc/features/multiplayer/matchmaking)) |
| **Cloud saves** | Auto-Cloud on the tournament and what a person picked, not the display settings, which belong to one PC ([cloud](https://partner.steamgames.com/doc/features/cloud)). Windows and Linux keep the files in different places, so both are set up |
| **Playtest** | a free second app with its own ID for testers, by sign-up or keys ([playtest](https://partner.steamgames.com/doc/features/playtest)). It needs its own pictures and a shorter review. *Recommendation:* yes, for the first strangers |
| **Updates** | in the Steam build our own updater is off (#559). Steam wants what a player needs to come through Steam |
| **Deck check** | asks for a reviewed build first, about a week ([Deck rules](https://partner.steamgames.com/doc/steamdeck/compat)). See [test-round.md](test-round.md) |

## After it: #537

Swap the number, take out the "Steam invites" switch and the Spacewar words, set the controller template, then try it with a real pad
and an invite to a friend whose game is closed. Everyone has to update at the same time: a game on 480 and one on our number can't see each other.

**UNRANKED's search opens by itself with the new number** (#553: `SteamLink.own_number`). So far it has only run against a stand-in. Before players get
it, on the real Steam:

1. Two PCs, two accounts, each alone on UNRANKED: they meet and play, and both are back in their lobby after it. This also shows whether Steam lets one
   PC keep the friends' lobby and the search's at the same time.
2. Two parties of two (four accounts): each pair on one side. Then B on the way there, and a host closed as the others come.
3. Two versions at once: they don't meet. Two PCs far apart: how the delay feels, and whether "farther after 15 seconds" is right.
4. Nobody else looking: bots after half a minute.
5. The words on the screens: `UiText.PARTY_WHY` "steam" is what a player without Steam reads then.

## Not verified

- The two agreements themselves: they show only after signing in. Read them, especially what they say about AI-made content and rights.
- Whether a person can start with one name and move to a company later, and how long that takes.
- Exactly which papers are asked for in your country, and Valve's cut (it is in the agreement, not on the pages read).
- Whether the new ID can be used for lobbies by a copy of the game that didn't come through Steam. Try it in step 5: today's downloads depend on it.
