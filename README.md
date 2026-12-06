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
| **Weather** | wttr.in (no key, IP location) | Personal cloud: rain + umbrella, snow + beanie, storm lightning, fog, sun + shades |
| **Your Mac** | IOKit / load avg / idle time / front app | Sleeps when you're away & welcomes you back, hungry at low battery, sweats under CPU load, dances to Music/Spotify, quiet in meetings |
| **Screen** | CGWindowList bounds | Stands on window title bars, rides windows you drag, falls off edges |

**Interact:** click = pet (hearts + status), double-click = jump, drag & throw him, right-click / menu bar for
cookie 🍪, chase mini-game, plan budget, **Demo mode** (force weather / energy / Claude events), sounds, chatty.

## Claude Code hooks (optional, for instant reactions)
Menu → *Copy Claude Code hooks config*, then merge into `~/.claude/settings.json`.
Hooks POST their JSON to `http://127.0.0.1:47823/event/{start,prompt,tool,stop,notify}` (localhost only).

## Notes
- Token budgets per plan are rough estimates (Pro 4M / Max5× 20M / Max20× 80M per 5h); pick yours in the menu.
- `Clawd --snapshot out.png` renders a contact sheet of all poses.
