# Clawd — a Claude screenmate for macOS

A tiny pixel Clawd who lives on your desktop, in the tradition of eSheep / Neko / desktop pets:
a borderless, transparent, always-on-top window that walks, falls, sits on your window title bars,
and reacts to your Claude usage, Claude Code, the weather and your Mac.

## Meet Clawd

<table>
  <tr>
    <td align="center" width="33%"><img src="docs/modes/idle-sunny.png" alt="Clawd: Idle · sunny" width="240"><br><b>Idle · sunny</b><br><sub>shades on when it's sunny</sub></td>
    <td align="center" width="33%"><img src="docs/modes/working.png" alt="Clawd: Working" width="240"><br><b>Working</b><br><sub>types away while Claude Code runs</sub></td>
    <td align="center" width="33%"><img src="docs/modes/celebrate.png" alt="Clawd: Celebrate" width="240"><br><b>Celebrate</b><br><sub>confetti when Claude finishes</sub></td>
  </tr>
  <tr>
    <td align="center" width="33%"><img src="docs/modes/needs-you.png" alt="Clawd: Needs you!" width="240"><br><b>Needs you!</b><br><sub>a ❗ when Claude wants permission</sub></td>
    <td align="center" width="33%"><img src="docs/modes/rain-umbrella.png" alt="Clawd: Rain" width="240"><br><b>Rain</b><br><sub>umbrella out in the rain</sub></td>
    <td align="center" width="33%"><img src="docs/modes/snow-beanie.png" alt="Clawd: Snow" width="240"><br><b>Snow</b><br><sub>beanie on when it's cold</sub></td>
  </tr>
  <tr>
    <td align="center" width="33%"><img src="docs/modes/tired-tokens.png" alt="Clawd: Tired tokens" width="240"><br><b>Tired tokens</b><br><sub>droopy and grey as tokens run low</sub></td>
    <td align="center" width="33%"><img src="docs/modes/sleeping.png" alt="Clawd: Sleeping" width="240"><br><b>Sleeping</b><br><sub>naps when you're away</sub></td>
    <td align="center" width="33%"><img src="docs/modes/giggle.png" alt="Clawd: Giggle" width="240"><br><b>Giggle</b><br><sub>tickle him with rapid clicks</sub></td>
  </tr>
  <tr>
    <td align="center" width="33%"><img src="docs/modes/hurt.png" alt="Clawd: Hurt" width="240"><br><b>Hurt</b><br><sub>poke too much and he needs a band-aid</sub></td>
    <td align="center" width="33%"><img src="docs/modes/dizzy.png" alt="Clawd: Dizzy" width="240"><br><b>Dizzy</b><br><sub>shake him around while dragging</sub></td>
    <td align="center" width="33%"><img src="docs/modes/fishing-bite.png" alt="Clawd: Fishing" width="240"><br><b>Fishing</b><br><sub>click fast when the bobber dips!</sub></td>
  </tr>
  <tr>
    <td align="center" width="33%"><img src="docs/modes/golden-catch.png" alt="Clawd: Golden catch" width="240"><br><b>Golden catch</b><br><sub>✨ the legendary golden fish ✨</sub></td>
    <td align="center" width="33%"><img src="docs/modes/caught-a-bug.png" alt="Clawd: Caught a bug" width="240"><br><b>Caught a bug</b><br><sub>a literal 🐛</sub></td>
    <td align="center" width="33%"><img src="docs/modes/bit.png" alt="Clawd: Bit" width="240"><br><b>Bit</b><br><sub>Clawd's tiny pet sidekick</sub></td>
  </tr>
</table>

<sub>Regenerate these with <code>swift run Clawd --snapshot-dir docs/modes</code>.</sub>

## Run
```bash
swift run                 # dev
./scripts/bundle.sh && open build/Clawd.app   # real app (no Dock icon, lives in menu bar as ✳︎ NN%)
```

## What Clawd does
| Signal | Source | Reaction |
|---|---|---|
| **Token energy** | `~/.claude/projects/**/*.jsonl` usage, rolling 5h window vs. plan budget | Walks slower, droopy eyes, greyer, yawns & naps as tokens run low; comments at 50/25/10% |
| **Claude Code working** | transcript files changing (no setup) or hooks (precise) | Sits at a laptop typing, ✻ sparkles, narrates tools ("🖥 running a command…") |
| **Claude finished** | `Stop` hook / transcript goes quiet | Jumps, confetti, "ding" |
| **Claude needs you** | `Notification` hook | Bounces with a ❗ and shows the permission message until you click him |
| **Weather** | wttr.in for San Francisco (no key; change with `defaults write Clawd location "City"`) | Short "weather moments" (on change, every ~5 min, or on request): rain + umbrella, snow + beanie, storm, fog, sun + shades |
| **Your Mac** | IOKit / load avg / idle time / front app | Sleeps when you're away & welcomes you back, hungry at low battery, sweats under CPU load, dances to Music/Spotify, quiet in meetings |
| **Screen** | CGWindowList bounds | Stands on window title bars, rides windows you drag, falls off edges |

## Interact

| Do this | Clawd does |
|---|---|
| Move your cursor | His eyes follow it everywhere; he waves when it comes near |
| Rub the cursor over him | Purrs (and heals faster if he's hurt) |
| Click | Pet: he tells you his status or a fact about himself |
| Double-click | Jumps |
| 4 fast clicks | Giggles |
| Drag & drop | Picks him up and drops him (whoosh + 8-bit thump on landing) |
| Right-click / menu bar ✳︎ | Fish 🐟, chase mini-game, fact, weather, plan budget, **Demo mode**, sounds, chatty |

### 🩹 Be gentle
- **Too many pokes** (8 clicks in 6s, or 3 tickle fits) hurt him for ~30s: band-aid, wince, limp, no jumping.
- **Too much dragging** (shaking or long swings) makes him dizzy when he lands.
- **Hard throws** = bonk.

### 🐾 Bit, Clawd's pet
- A tiny Clawd who trots behind him, hops onto windows to follow, and pops back if they get separated.
- Naps when he naps, bounces when he celebrates, and gets the zoomies every couple of minutes.
- Talks in brown-bordered bubbles: random squeaks, reactions to Clawd (celebrations, injuries, fish, naps, Claude needing you), and little two-line chats with him.
- Click Bit for hearts, or drag Bit around. Toggle Bit in the menu.

### 🎣 Fishing
- Every so often Clawd sets up a tiny pond and casts a line.
- When the bobber dips with a ❗, **click him to reel it in**. Helping him gives 3× the odds of a ✨legendary golden fish✨; miss it and it might get away.
- Catches: a fish (he eats it or gives it to Bit), a golden fish, an old boot 👢, or a literal bug 🐛.
- Fish bite more when SF is rainy or overcast. Your fishing log is in the menu.

### 🔊 Sounds & style
- Keyboard typing while he works, a whoosh when you drop him, an 8-bit thump when he lands (louder for bigger drops), and an 8-bit "hurt" blip when he's injured, bonked or lands hard.
- Speech bubbles are 8-bit too: a hand-drawn 5×7 pixel font with pixelated emoji.

## Claude Code hooks (optional, for instant reactions)
Menu → *Copy Claude Code hooks config*, then merge into `~/.claude/settings.json`.
Hooks POST their JSON to `http://127.0.0.1:47823/event/{start,prompt,tool,stop,notify}` (localhost only).

## Notes
- Token budgets per plan are rough estimates (Pro 4M / Max5× 20M / Max20× 80M per 5h); pick yours in the menu.
- `Clawd --snapshot out.png` renders a contact sheet of all poses; `Clawd --snapshot-dir docs/modes` writes one PNG per pose (the README gallery).
