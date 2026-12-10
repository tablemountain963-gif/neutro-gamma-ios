# Dashboard parity

Source: the production Next.js dashboard at `https://neutro-gamma.vercel.app` (read only; not modified). iOS follows DesignBot v2 (`docs/design/SWIFTUI_HANDOFF_V2.md`) and stays on SPY, QQQ, and IWM. Read-only: no order placement and no calls that change the watcher (`POST /api/strategy/swap`, `/api/ingest`, `/api/failover`).

Status: **done** matches the dashboard behavior for this phone, **partial** shows the same data in a thinner form, **missing** is not on screen yet.

Refresh on the web is SWR `useData(keys, rthMs, offMs)` against `GET /api/data?keys=…` (ETag, 30s/300s unless noted) plus one `/api/tick` poller (2s in the dash window, 30s off, paused while hidden). iOS polls the same routes from `TerminalStore`.

## Pages

| Dashboard surface | What it shows | API and fields | iOS | Status |
|---|---|---|---|---|
| Live Map `/` hero | Spot, name, prior close, change, session high/low, sparkline | `GET /api/tick` `spots`, `prior_close`; `GET /api/data` `bars/SYM` | Live Map hero | partial |
| Live Map regime | Net GEX, delta-adjusted GEX, playbook sentence | tick `cap.net_gex`, `cap.net_da`; `playbook` | Live Map regime card | partial |
| Live Map key levels | Call wall, king, put wall, flip, expected move | `cap.levels`, `GET /api/gmap/SYM` `levels.flip`, `straddle`, `flip_src` | Live Map level rows | partial |
| Live Map price chart | 1-minute price with level lines | `bars/SYM.bars`, walls, VWAP, EM | Candles, volume, VWAP, level rules, 1/5/15m, scrub | done |
| Live Map gamma profile | Vertical GEX bars around spot | `state/SYM.chart` or `cap.chart` | GEX or DAG bars, ±1–4%, strike scrub | done |
| Live Map heatmap | Strike by time GEX | `state/SYM.heat`, else tick `hist`, else gmap `heat` | Node strength canvas with spot path and a drag column | done |
| Live Map GEX timeline | Net GEX over the session | `state/SYM.timeline` | Net GEX area, All/2h/1h/30m, scrub reads spot, flip, and walls | done |
| Live Map volume read | RVOL and baseline | `bars/SYM.vol`, `rvol`, `baseline_n` | Day type, RVOL, VWAP side, POC, high-volume nodes, RVOL line | done |
| Live Map open positions | Live marks from the tick | tick `trades`, `open_pnl` | Open-positions card, index only | partial |
| Live Map overnight panel | Notes while `tick.overnight.on` | tick `overnight` | Session banner only | partial |
| Live Map feed chip | Stale feed count | tick `feeds.stale_n` | Feed pill age and source | partial |
| Gamma Map `/map` ladder | Strikes, GEX bars, touch, spot and flip dividers | `GET /api/gmap/SYM`, tick `cap`, `hist` | Gamma Map | partial |
| Gamma Map controls | Raw vs delta-adjusted, range, baseline | gmap + hist snaps | ALL/KEY and distance ruler; sqrt bars | partial |
| Gamma Map KPIs | IV, ATR, king drift, flip regime | gmap `iv`, `atr5`, `king_drift`, `flip_regime`, `em_1sd` | KPI strip, plus a touch-odds sheet | done |
| Gamma Map replay | Scrub stored captures | tick `hist`, gmap `trail` | Replay slider; no king trail | partial |
| Signals `/signals` and `/playbook` | Cards, alignment, entry/target/stop, reason | `playbook`, `signals`, `meta` 60s/300s | Cards for the selected symbol | partial |
| Signals watch feed | Bias log | `playbook.live.bias_logs` | Current bias and the session's changes, with the reason | done |
| Trades `/trades` | Open and closed, filters, live marks, CSV | `trades_open`, `trades_closed` 30s/300s; tick `trades` | Empty until a real index trade; no filters or CSV | partial |
| Shadows `/shadows` | Exit and entry shadows, by setup | `shadows` 60s/300s | Net and win count only | partial |
| Shadows swap | Changes the live exit rule | `POST /api/strategy/swap` | Omitted on purpose (read-only) | done |
| UOA `/uoa` | Scanner, mid vs ask-bid, profiles, daily bars | `uoa` 60s/300s | Off-state explanation | partial |
| P&L `/pnl` | 1-contract stats, equity curve, by symbol | `trades_closed`, `meta` | Index stats from `closed[]` when not in demo | partial |
| Learning `/learning` | Scorecard, journal, brief | `playbook`, `journal`, `docs`, `signals` | Latest brief only | partial |
| Research `/research` | AUC, early warning, forward links, live scores | `research` 120s/600s | Session count only | partial |
| Belief `/belief` | Thesis, regime odds, landing zone, defense | `belief`, `landing_zones`, `defense`, `t226_status` 30s/300s | Explanation of when it publishes | partial |
| Review `/review` | What happened, hypotheses, game plan | `hypotheses`, `belief` | Explanation of the nightly job | partial |
| Book `/book` | Regimes, questions, audit, OPRA readiness | `strategy_book` 300s | Explanation only | partial |
| Context `/context` | Zones, implied move, closing map, tape | `ctx` 15s/60s | Zone cards for SPY, QQQ, IWM. Futures dropped | partial |
| Journal `/journal` | Ideas | `journal`, `signals` | Folded into Learning | partial |
| Brief `/brief` | Premarket note | `docs` | Folded into Learning | partial |
| Status bar | Session, lag, feeds, leader, VIX, per-symbol spot | tick; `meta`; `GET /api/leader` 60s | One market pill and one feed pill | partial |
| Login | Password session | `POST /api/login` | Settings sign-in | done |
| Logout | Ends the session | `POST /api/logout` | Settings log out | done |
| Command palette and keyboard help | Desktop only | none | Not on the phone | done |
| Sound watcher | Pings on new signals | `signals` | Haptics per the iOS spec, not a chime | partial |

## Endpoints iOS already calls

| Endpoint | Used for | iOS |
|---|---|---|
| `GET /api/tick?sym=&cap=&hist=` | Spot, positions, capture, history | yes |
| `GET /api/gmap/SYM` | Flip, straddle, touch, levels | yes |
| `GET /api/data?keys=` | Store payloads listed above | yes, per tab |
| `GET /api/live/SYM` | One-shot grid if the tick has no capture | yes, RTH only |
| `GET /api/leader` | Leader chip | fetched, not shown as its own chip |
| `GET /api/health` | Reachability | yes |
| `POST /api/login`, `POST /api/logout` | Session | yes |
| `POST /api/strategy/swap`, `/api/ingest`, `/api/failover` | Mutating | never |

## Counts

| Status | Rows |
|---|---|
| done | 11 |
| partial | 24 |
| missing | 0 |

0 of 35 surfaces are missing. `scripts/check_parity.py` fails the build if a row goes back to missing. Partial rows are the next increment.
