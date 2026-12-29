# UNO! Party (Godot 4 • Android APK)

A vibrant, cartoony **4-player landscape Android LAN UNO! Card Game** built with **Godot 4** (GDScript) for playing with friends over the same Wi-Fi network or mobile hotspot — no internet required.

## Cartoony Landscape UI & 4-Player Tabletop

- **Cartoony 16:9 Landscape Main Menu:** Comic-outlined glossy UI with sunburst themes (**Day / Sunset / Night**), animated tappable fanned UNO! cards, quick preset chips, Profile & Nearby LAN Room popups, and **1-Tap Quick Play vs 3 Bots**.
- **4-Player Card Deck Tabletop:** Classic around-the-table seating (Left, Top, Right opponents with cartoon avatars & fanned card backs + your curved fanned card hand at the bottom), animated glowing turn-direction ring around the Draw & Discard piles, active color orb, and starburst **UNO!** shout button.
- **Customizable Host Lobby & 6 UNO! Presets:**
  1. **Classic UNO!** — Standard 108-card rules, Draw 1, UNO! callout penalty.
  2. **Chaos Stack** — Stack `+2` and `+4` freely, **Jump-In** on exact matches out of turn, and **Draw Until Playable**.
  3. **7-0 Swap Madness** — Playing a **7** steals any player's hand; playing a **0** rotates EVERY hand around the table.
  4. **UNO! No Mercy** — Adds **Wild +6**, **Wild +10**, **Skip Everyone**, **Discard All of Color**, and a **25-card Mercy Knockout** limit.
  5. **Speed Blitz** — 5 starting cards, 10-second shot clock, Jump-In enabled.
  6. **Team Co-Op (2v2)** — Team A vs Team B; win together when either teammate empties their hand first.
- **Per-Rule Host Customization:** Hosts can toggle any individual house rule (Starting Hand `5/7/10`, Stacking `Off/Same/Escalating`, Draw `1/Until Playable`, `7-0 Swap`, `Jump-In`, `UNO! Callout`, `No Mercy Deck`, `Mercy Limit`, **Match Timer** `Off/3m/5m/10m`, **Turn Timer** `Off/5s/10s/15s/20s/30s`, `Team Co-Op`) with live sync to all connected phones.

## Gameplay, Bots, Touch Controls & Accessibility (v1.5.0)

- **Separate Match & Turn Clocks:** Configure match duration (`Off`, `3m`, `5m`, `10m`) and turn shot clock (`Off`, `5s`, `10s`, `15s`, `20s`, `30s`) independently while preserving all six preset defaults. Disabled clocks stay hidden and never trigger false final-minute warnings or turn timeouts; enabled turns display a host-driven countdown ring directly around the active player's avatar.
- **Four Fair Bot Levels:** Choose **Easy**, **Normal** (default), **Hard**, or **Expert** per bot directly in the host lobby. Bots only use public table information and their own hand (never peeking at opponent hands or the hidden deck), and delay UNO! catches slightly so human players have time to react.
- **Unified Touch Controls & Large Hands:** Tap to play, **drag a card to the discard pile**, or **press and hold for 400 ms** to inspect a zoomed card preview (moving cancels the hold; previews, scrolls, and cancelled drops never play a card on release). Hands with more than 12 cards switch to smooth horizontal scrolling across 100%, 125%, and 135% zoom, and Wild Color / 7-Swap pickers include a **Cancel** button.
- **Hand Sorting & Arrange Mode:** Pick **Color**, **Value**, or **Manual** hand sorting in Settings, or tap **⇅ ARRANGE** at the table to drag cards into any custom local order preserved across draws and timer refreshes.
- **Public Action History, Visual Polish & Comfort Settings:** Toggle the **📜** drawer to view the latest 5 public table actions (drawn card faces stay private). Stacked penalties scale visually across `+2`, `+4`, and `+6+` stacks, and Settings adds **Reduced Motion**, **Screen Shake** (`Off / Low / Normal`), a **30 / 60 FPS** frame rate cap, and **opt-in Voice Cues**.
- **LAN Protocol Versioning:** Rooms broadcast their protocol version over LAN discovery and provide clear update guidance if devices are running incompatible app versions.

## Offline audio

Tap **SOUND** on the home screen, in the lobby or at the table to set sound effects and music independently. Move either slider to zero to mute it. Each device saves its settings in `user://audio.cfg`. Opening the controls keeps the match and turn clock running. The **Sound Effects** switch in Settings mutes effects and restores your last nonzero volume when switched back on. Music keeps its own level.

Card throws have a swish and a landing tap. Jump-Ins, successful catches, stacked penalties and passes each have their own cue. Each of the six emotes plays a short effect when its bubble appears. Disable **In-Game Emotes** to hide and silence them, or mute effects to keep just the visuals.

Profile controls give different sounds for avatar picks, ring colors, randomizing and saving. In the lobby, you hear human players join, leave or change their ready status. The first roster and subsequent refreshes with no changes stay quiet.

When you have no playable card, the draw arrow gets a single prompt in place of the usual turn chime. Only the player who needs to draw hears it. The bounce animation stays silent. With **Draw Hint Arrow** disabled, you hear the regular turn chime instead.

The host includes a sequence number and a list of public cues in each reliable state update. Each phone plays a new action once, adds its own turn chime and last-three-seconds countdown, and selects the round result for its player or team. Optional **Voice Cues** are off by default in Settings and reuse cleared bundled clips when enabled. All sounds and the looping instrumental are bundled under `assets/audio/` and were generated with Sound and edited for this project.

## Download Android APK

- **GitHub Releases:** Download `uno-party.apk` directly from [Releases](https://github.com/maynbyte/lan-coop-card-party/releases).
- **GitHub Actions:** Pushes to `main` run headless tests and Android upgrade checks. A stable public release is explicitly published from `main` using the owner-controlled Android signing key. See [Android release signing](docs/android-release-signing.md).

## Running & Testing Locally

```bash
godot --headless --path . --import
godot --headless --path . res://tests/TestRunner.tscn
```
