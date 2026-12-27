# UNO! LAN Party (Godot 4 • Android APK)

An interactive **Android LAN UNO! Card Game** built with **Godot 4** (GDScript) for playing with friends over the same Wi-Fi network or mobile hotspot — no internet required.

## Interactive Main Menu & UNO! Base Game

- **Interactive Main Menu:** Animated, tappable fanned UNO! cards that shift the ambient spotlight & reveal tips, built-in **Arcade / Neon / Felt** theme switcher, collapsible Profile & LAN Room drawers, and **1-Tap Quick Play vs 3 Bots**.
- **Customizable Host Lobby & 6 UNO! Presets:**
  1. **Classic UNO!** — Standard 108-card rules, Draw 1, UNO! callout penalty.
  2. **Chaos Stack** — Stack `+2` and `+4` freely, **Jump-In** on exact matches out of turn, and **Draw Until Playable**.
  3. **7-0 Swap Madness** — Playing a **7** steals any player's hand; playing a **0** rotates EVERY hand around the table.
  4. **UNO! No Mercy** — Adds **Wild +6**, **Wild +10**, **Skip Everyone**, **Discard All of Color**, and a **25-card Mercy Knockout** limit.
  5. **Speed Blitz** — 5 starting cards, 10-second shot clock, Jump-In enabled.
  6. **Team Co-Op (2v2)** — Team A vs Team B; win together when either teammate empties their hand first.
- **Per-Rule Host Customization:** Hosts can toggle any individual house rule (Starting Hand `5/7/10`, Stacking `Off/Same/Escalating`, Draw `1/Until Playable`, `7-0 Swap`, `Jump-In`, `UNO! Callout`, `No Mercy Deck`, `Mercy Limit`, `Turn Timer`, `Team Co-Op`) with live sync to all connected phones.

## Download Android APK

- **GitHub Releases:** Download `lan-coop-card-party.apk` directly from [Releases](https://github.com/maynbyte/lan-coop-card-party/releases).
- **GitHub Actions:** Every push to `main` automatically runs the Godot 4.8 headless test suite and builds a signed debug APK.

## Running & Testing Locally

```bash
godot --headless --path . --import
godot --headless --path . res://tests/TestRunner.tscn
```
