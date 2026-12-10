# Dashboard parity

Source: the production Next.js dashboard at `https://neutro-gamma.vercel.app` (read only; not modified). iOS follows DesignBot v2 (`docs/design/SWIFTUI_HANDOFF_V2.md`) and stays on SPY, QQQ, and IWM. Read-only: no order placement and no calls that change the watcher (`POST /api/strategy/swap`, `/api/ingest`, `/api/failover`).

Status: **done** matches the dashboard behavior for this phone, **partial** shows the same data in a thinner form, **missing** is not on screen yet.

Refresh on the web is SWR `useData(keys, rthMs, offMs)` against `GET /api/data?keys=…` (ETag, 30s/300s unless noted) plus one `/api/tick` poller (2s in the dash window, 30s off, paused while hidden). iOS polls the same routes from `TerminalStore`.

## Pages

| Dashboard surface | What it shows | API and fields | iOS | Status |
|---|---|---|---|---|
| Live Map `/` hero | Spot, name, prior close, change, session high/low, sparkline | `GET /api/tick` `spots`, `prior_close`; `GET /api/data` `bars/SYM` | Spot, day change, session high/low, sparkline | done |
| Live Map regime | Net GEX, delta-adjusted GEX, playbook sentence | tick `cap.net_gex`, `cap.net_da`; `playbook` | Live Map regime card | done |
| Live Map key levels | Call wall, king, put wall, flip, expected move | `cap.levels`, `GET /api/gmap/SYM` `levels.flip`, `straddle`, `flip_src` | Live Map level rows | done |
| Live Map price chart | 1-minute price with level lines | `bars/SYM.bars`, walls, VWAP, EM | Candles, volume, VWAP, level rules, 1/5/15m, scrub | done |
| Live Map gamma profile | Vertical GEX bars around spot | `state/SYM.chart` or `cap.chart` | GEX or DAG bars, ±1–4%, strike scrub | done |
| Live Map heatmap | Strike by time GEX | `state/SYM.heat`, else tick `hist`, else gmap `heat` | Node strength canvas with spot path and a drag column | done |
| Live Map GEX timeline | Net GEX over the session | `state/SYM.timeline` | Net GEX area, All/2h/1h/30m, scrub reads spot, flip, and walls | done |
| Live Map volume read | RVOL and baseline | `bars/SYM.vol`, `rvol`, `baseline_n` | Day type, RVOL, VWAP side, POC, high-volume nodes, RVOL line | done |
| Live Map open positions | Live marks from the tick | tick `trades`, `open_pnl` | Index rows with entry, mark, peak, and P&L | done |
| Live Map overnight panel | Notes while `tick.overnight.on` | tick `overnight` | Banner with the overnight label and the latest notes | done |
| Live Map feed chip | Stale feed count | tick `feeds.stale_n` | Feed pill plus the critical/idle count under the header | done |
| Gamma Map `/map` ladder | Strikes, GEX bars, touch, spot and flip dividers | `GET /api/gmap/SYM`, tick `cap`, `hist` | Gamma Map | done |
| Gamma Map controls | Raw vs delta-adjusted, range, baseline | gmap + hist snaps | ALL/KEY, distance, ±1/2/3%, raw and DAG columns, sqrt bars | done |
| Gamma Map KPIs | IV, ATR, king drift, flip regime | gmap `iv`, `atr5`, `king_drift`, `flip_regime`, `em_1sd` | KPI strip, plus a touch-odds sheet | done |
| Gamma Map replay | Scrub stored captures | tick `hist`, gmap `trail` | Slider with flip and the King from the trail | done |
| Signals `/signals` and `/playbook` | Cards, alignment, entry/target/stop, reason | `playbook`, `signals`, `meta` 60s/300s | Index cards with alignment, RVOL, entry, stop, target, and reason | done |
| Signals watch feed | Bias log | `playbook.live.bias_logs` | Current bias and the session's changes, with the reason | done |
| Trades `/trades` | Open and closed, filters, live marks, CSV | `trades_open`, `trades_closed` 30s/300s; tick `trades` | Index book, day/setup/result filters, detail sheet, share CSV | done |
| Shadows `/shadows` | Exit and entry shadows, by setup | `shadows` 60s/300s | Today net, each exit and entry shadow, active profile read-only | done |
| Shadows swap | Changes the live exit rule | `POST /api/strategy/swap` | Omitted on purpose (read-only) | done |
| UOA `/uoa` | Scanner, mid vs ask-bid, profiles, daily bars | `uoa` 60s/300s | Scanner state, mid versus ask-bid, profiles, index symbols, daily bars | done |
| P&L `/pnl` | 1-contract stats, equity curve, by symbol | `trades_closed`, `meta` | One-contract net, win count, per-symbol totals, gold equity curve | done |
| Learning `/learning` | Scorecard, journal, brief | `playbook`, `journal`, `docs`, `signals` | Hit rate, by source, index journal ideas, and the brief | done |
| Research `/research` | AUC, early warning, forward links, live scores | `research` 120s/600s | Out-of-sample AUC, folds, early warning, forward links, live scores | done |
| Belief `/belief` | Thesis, regime odds, landing zone, defense | `belief`, `landing_zones`, `defense`, `hypotheses`, `t226_status` 30s/300s | Regime odds, thesis, landing band, defense, for the selected symbol | done |
| Review `/review` | What happened, hypotheses, game plan | `hypotheses`, `belief` | What happened, pass/fail bar, next-session game plan | done |
| Book `/book` | Regimes, questions, audit, OPRA readiness | `strategy_book` 300s | Regimes, questions, audit, OPRA entitlement | done |
| Context `/context` | Zones, implied move, closing map, tape | `ctx` 15s/60s | Zones, implied move, closing walls, off-exchange tape. Futures dropped | done |
| Journal `/journal` | Ideas | `journal`, `signals` | Index ideas on Learning | done |
| Brief `/brief` | Premarket note | `docs` | Premarket note on Learning | done |
| Status bar | Session, lag, feeds, leader, VIX, per-symbol spot | tick; `meta`; `GET /api/leader` 60s | One market pill, one feed pill, then VIX, leader, and feed health | done |
| Login | Password session | `POST /api/login` | Settings sign-in | done |
| Logout | Ends the session | `POST /api/logout` | Settings log out | done |
| Command palette and keyboard help | Desktop only | none | Not on the phone | done |
| Sound watcher | Pings on new signals | `signals` | Haptics for flip, proximity, and new signals. No chime | done |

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
| done | 35 |
| partial | 0 |
| missing | 0 |

35 of 35 surfaces are done. `scripts/check_parity.py` fails the build if a row goes back to missing.
