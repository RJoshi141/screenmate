# Clawd — a Claude screenmate for macOS

A tiny pixel Clawd who lives on your desktop, in the tradition of eSheep / Neko / desktop pets:
a borderless, transparent, always-on-top window that walks, falls, sits on your window title bars,
and reacts to your Claude usage, Claude Code, the weather and your Mac.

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

**Interact:** his eyes track your cursor everywhere; he waves when it visits and purrs when you rub it over him.
Click = pet (status or a fact about himself), double-click = jump, 4 fast clicks = giggle.
**Be gentle:** poking too much (8 clicks in 6s, or 3 tickle fits) injures him for ~30s: band-aid, wince, limp, no jumping;
rubbing heals him faster. Dragging him around too much (shaking or long swings) makes him dizzy when he lands; hard throws = bonk.
Sounds: keyboard typing while he works at his laptop, a falling whoosh when you drop him, a synthesized 8-bit thump when he lands (louder for bigger drops), an 8-bit "hurt" blip when he gets injured, bonked or lands hard.
**Bit, Clawd's pet:** a tiny Clawd who trots behind him, hops up onto windows to follow, naps when he naps,
bounces when he celebrates, gets the zoomies every couple of minutes, and pops back to him if they get separated.
Bit talks too (brown-bordered bubbles): random squeaks, reactions to Clawd (celebrations, injuries, fish, naps,
Claude needing you), and little two-line conversations with Clawd. Click Bit for hearts, drag Bit around. Toggle in the menu.
**🎣 Fishing:** every so often Clawd sets up a tiny pond and casts a line. When the bobber dips with a ❗, click him to
reel it in (3× the odds of a ✨legendary golden fish✨); miss it and it might get away. Catches: fish (he eats it or
gives it to Bit), golden fish, an old boot 👢, or a literal bug 🐛. Fish bite more when SF is rainy/overcast.
Your fishing log is in the menu.
Right-click / menu bar: fish 🐟, chase mini-game, fact, weather, plan budget, **Demo mode**, sounds, chatty.
Speech bubbles are 8-bit: a hand-drawn 5×7 pixel font with pixelated emoji.

## Claude Code hooks (optional, for instant reactions)
Menu → *Copy Claude Code hooks config*, then merge into `~/.claude/settings.json`.
Hooks POST their JSON to `http://127.0.0.1:47823/event/{start,prompt,tool,stop,notify}` (localhost only).

## Notes
- Token budgets per plan are rough estimates (Pro 4M / Max5× 20M / Max20× 80M per 5h); pick yours in the menu.
- `Clawd --snapshot out.png` renders a contact sheet of all poses.
