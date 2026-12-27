# LAN Co-Op Card Party (Godot 4 • 5-in-1 Android APK)

A **5-in-1 LAN Co-Op Party Card Game Pack** built with **Godot 4** (GDScript) for Android phones over the same Wi-Fi network or mobile hotspot — no internet required.

## Included Co-Op Card Games

1. **Dungeon Rush** *(Real-Time • 1–6 players)*
   Beat 10 dungeon obstacles + a Final Boss before a 3-minute clock runs out. No turns—slam matching symbol cards simultaneously, coordinate Wild/Rally cards, and fire class Hero Skills.
2. **Blind Hand** *(Deduction • 2–5 players)*
   *Hanabi*-inspired co-op where you see **every teammate's cards except your own**. Spend shared Clue Tokens to give color or number hints and build all 5 color stacks from 1 to 5.
3. **Boss Battler** *(Strategy Deckbuilder • 1–4 players)*
   Defeat a 3-Boss gauntlet (*Iron Golem*, *Venom Hydra*, *Dread Dragon*) as Guardian, Stormcaster, Luminary, or Alchemist. Chain co-op elemental combos (**WET + Lightning = 2x**, **OILED + Fire = +12 Ignite**), shield/heal teammates, and draft reward cards between bosses.
4. **Secret Clue** *(Party Word-Card • 2–8 players)*
   *Just One*-inspired word-card game. The Guesser never receives the secret word on their phone; teammates lock in 1-word clues, and matching/invalid clues automatically cancel out before reveal.
5. **Crisis Survival** *(Simultaneous Survival • 1–6 players)*
   Keep *S.S. Horizon* alive through 7 escalating shipwide disasters (*Hull*, *Power*, *Oxygen*, *Morale*). Pass cards directly from your hand to a teammate's phone and lock in action cards simultaneously.

---

## Features

- **Zero-Config LAN Auto-Discovery:** Host broadcasts over UDP (`42425`) to global and local subnet broadcast addresses (works on both home Wi-Fi routers and Android phone hotspots), with **Manual IP Join** fallback.
- **Host-Authoritative Multiplayer (`ENet` on port `42424`):** Per-peer state filtering guarantees hidden-hand games (*Blind Hand*, *Secret Clue*) never leak private data across the network.
- **Switch Games Without Leaving the Room:** Pick any of the 5 modes from the shared Lobby.
- **Optional AI Bot Teammates:** Tap **+ Add Bot** in the Lobby to play solo or pad out a small group.
- **Mobile-First Portrait UI:** Built for `720x1280` responsive portrait touchscreens with reusable `CardView` widgets.

---

## Project Structure

```text
├── project.godot
├── export_presets.cfg          # Preconfigured Android APK preset with LAN/Wi-Fi permissions
├── data/                       # JSON decks (heroes, bosses, party words, crises)
├── scenes/
│   ├── Main.tscn               # Root router (Home -> Lobby -> GameShell)
│   ├── HomeScreen.tscn         # Profile, Host, UDP Room Scanner, Direct IP Join
│   ├── LobbyScreen.tscn        # Roster, Bot controls, 5-in-1 Mode Picker
│   ├── GameShell.tscn          # Top HUD, toast alerts, dynamic mode mount
│   └── ui/CardView.tscn        # Reusable interactive Card widget
├── scripts/
│   ├── autoload/
│   │   ├── ThemeManager.gd     # Dark tabletop mobile UI theme
│   │   ├── LanDiscovery.gd     # UDP LAN room announcer & scanner
│   │   └── NetworkManager.gd   # ENet Host/Client, roster, bots, per-peer RPC sync
│   ├── core/
│   │   ├── CardData.gd         # Deck JSON loader & shuffler
│   │   ├── GameRegistry.gd     # Metadata registry for all 5 modes
│   │   └── GameModeBase.gd     # Pluggable base class for game modes
│   ├── ui/                     # Screen & CardView scripts
│   └── modes/                  # All 5 co-op card game implementations
└── tests/
    └── run_tests.gd            # Headless automated test suite
```

---

## Running & Testing Locally

1. Open the project folder in **Godot 4.8** (or Godot 4.4+).
2. Press **F5** to launch.
3. To test multiplayer on one computer:
   - In Godot Editor: **Debug → Customize Run Instances → Enable Multiple Instances (2–4)**, then press **F5**.
   - Host a room on Instance 1; Instance 2 will auto-discover it (or connect to `127.0.0.1`).
   - Or click **+ Add Bot** in the Lobby to test any mode solo.

### Run Automated Headless Tests

```bash
godot --headless --path . --import
godot --headless --path . res://tests/TestRunner.tscn
```

---

## Getting / Building the Android APK

### Download Ready-to-Install APK
- **GitHub Releases:** Download `lan-coop-card-party.apk` directly from the [Releases](https://github.com/maynbyte/lan-coop-card-party/releases) page on your Android phone.
- **GitHub Actions (Latest Build):** Every push to `main` (or manual trigger of **Build Android APK** in the **Actions** tab) automatically builds and uploads a fresh `lan-coop-card-party-apk` artifact.

### Build Locally in Godot 4.8
`export_presets.cfg` is preconfigured with the required Android LAN permissions (`INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE`, `CHANGE_WIFI_MULTICAST_STATE`) and `*.json` deck filters.

1. Install **Godot 4.8** and download Android Export Templates (**Editor → Manage Export Templates**).
2. Configure **Android SDK** (including `build-tools;36.1.0`) & a **Debug Keystore** in **Editor → Editor Settings → Export → Android** (see [Godot Android Export Docs](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html)).
3. Open **Project → Export…**, select the **Android** preset, and click **Export Project…** to generate `build/lan-coop-card-party.apk`.
4. Share the APK with your friends (or install via `adb install build/lan-coop-card-party.apk`).

### Playing Over LAN / Mobile Hotspot
- Connect all phones to the **same Wi-Fi network**, OR have one phone turn on its **Mobile Hotspot** (no mobile data required) and connect the other phones to it.
- One player taps **Create LAN Room (Host)**; everyone else taps the room in **Nearby LAN Rooms** (or types the Host IP shown in the lobby).
