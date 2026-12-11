# TABS_INVENTORY — Neutro Gamma (Phase 1)

Source of truth: `components/Nav.tsx:9` `LINKS` and `app/(app)/*/page.tsx`. Tab count in the deployed nav = **13**:

`Live Map (/) · Gamma Map (/map) · Signals (/signals) · Trades (/trades) · Shadows (/shadows) · UOA (/uoa) · P&L (/pnl) · Learning (/learning) · Research (/research) · Belief (/belief) · Review (/review) · Book (/book) · Context (/context)`

* The brief's list ends "… Review, Bot, plus others". There is **no "Bot" tab**. "Bot" ≈ **Book** (`/book`, component `StrategyBook`, store key `strategy_book`, shows the nightly strategy book and pre-registered variants). The **13th tab is Context** (`/context` → `ContextLayers`, store key `ctx`, "Context layers": mapped gamma zones, implied move, closing 0DTE map, constituents, activity, ratios, GEX refresh). (If "Bot" in the brief meant a trading-bot status screen, no such tab exists; box/leader status is the `LeaderChip` + `/api/leader` in the status bar.)
* Alias routes (not separate tabs): `/playbook → Signals`, `/journal → Learning`, `/brief → Learning` (Nav.tsx:10 `ALIAS`).
* Global chrome on every tab (`StatusBar`): `meta` + `trades_open` via `useData(BAR_KEYS, 30 s, 300 s)`, `/api/tick` (lag chip, feeds chip, session chip, VIX), `/api/leader` 60 s, per-symbol regime/PnL chips from `meta.topbar`. `SoundWatcher` polls `signals` 30 s/300 s (audio ping; skip on iOS or map to haptics/local notification).
* Web cadence key: RTH = Mon–Fri 09:30–16:15 ET (`market.isRTH`), "dash window" = Mon–Fri 07:00–17:00 ET (`isDashLive`). Intervals shown as `RTH / off`.

| # | Tab | Route(s) the page uses | Refresh | Phase-2 type status |
|---|---|---|---|---|
| 1 | Live Map | `/api/tick` (+cap +hist optional), `/api/data` `state/SYM, bars/SYM, meta, scan` 30 s / 300 s, `playbook` 60 s / 300 s, `/api/live/SYM` fallback once | tick 2 s (30 s off-window) | typed (Tick, Capture, State, Bars, Meta, Scan); playbook = JSONValue |
| 2 | Gamma Map | `/api/gmap/SYM`, `/api/tick` with `hist=` | gmap 20 s dash-window / 300 s | typed (GmapResponse, Hist, Capture) |
| 3 | Signals | `/api/data` `playbook, meta` 60 s / 300 s; source "detector" adds `signals` 60 s / 300 s | | JSONValue |
| 4 | Trades | `meta, trades_open, trades_closed` 30 s / 300 s + live tick marks | | typed (OpenTradeRow, ClosedTradeRow); metrics = JSONValue |
| 5 | Shadows | `shadows` or `shadows_<seg>` 60 s / 300 s; `GET /api/strategy/swap` (read) | | JSONValue |
| 6 | UOA | `uoa` 60 s / 300 s | | JSONValue |
| 7 | P&L | `meta, trades_closed` 30 s / 300 s | | typed (ClosedTradeRow) |
| 8 | Learning | sub-tabs: scorecard (`playbook, meta` 60 s / 300 s) · journal (`journal, signals` 120 s / 600 s) · learning/findings/observations/brief (`docs` 300 s / 900 s) | | JSONValue |
| 9 | Research | `research` 120 s / 600 s | | JSONValue |
| 10 | Belief | `belief, landing_zones, defense, hypotheses, t226_status` 30 s / 300 s | | JSONValue |
| 11 | Review | `hypotheses, belief` 30 s / 300 s | | JSONValue |
| 12 | Book | `strategy_book` 300 s / 300 s | | JSONValue |
| 13 | Context | `ctx` **15 s / 60 s** | | JSONValue |

Top-level fields of each store payload are in `fixtures/data_*.json` (listed per tab below).

## 1. Live Map (`/`, `components/Dashboard.tsx`, `Live.tsx`)
* **Header**: symbol tabs (SPY QQQ IWM) with regime dot (`net_gex` sign), spot, change; chips: LIVE/market-closed (`src`), `capture h:mm:ss PM ET · Ns ago`, `scan <time>` (`scan.symbols[SYM].scanned_at`), `FeedChip` (`stale_n, other_n`), refresh button.
* **Hero**: spot (live tick `spots[SYM].p` ?? `engine_spot.price` ?? `spot`), change vs `prior_close_spot`, regime banner + playbook sentence, `H/L` from `bars.vol`, sparkline (`bars.bars[].c` + prior-close line). KPI cards: 0DTE net GEX (+ "context: all-expiry …" from `ctx_all`), 0DTE net DAG, zero gamma (`state.zero_gamma`; "near: low confidence" when within 0.3·EM of spot), King node, call wall, put wall, implied move, RVOL, VWAP, "Gamma map 0DTE".
* **Open positions strip** (`LiveTrades`, tick.trades): per row symbol/option, entry→mark, `pnl`, `ret`, peak, `to_target`/`to_stop`, `mark_src` ("1s" = ESTIMATED, else REAL chain quote), ratchet/lock/half flags; total `open_pnl`; ITM chip; AgeBadge. Flat = "flat".
* **Charts**: price + levels (CW, PW, zero γ, King, VWAP, ±IM), net-GEX timeline (`state.timeline` + live `cap.tl` every ≥30 s, ring of 40 caps), heat map (`state.heat` + live `cap.heat` columns), strike bars (`chart` rows), playbook marks.
* **States**: skeleton while no data · `banner "Data error: …"` on fetch error · **stale** banner when `state.mode=="live"` and `captured_at` > 15 min old · chip text: `LIVE GRID` (/api/live) / `LIVE · capture` (tick cap) / `LIVE · box` (state live) / `MARKET CLOSED` · AgeBadge colour (green/amber/red, 5/30 s; overnight 45/90 s) · empty store ⇒ `tick:null` ⇒ "live —" · closed market: `state.mode=="close"`, hero shows last close capture, feeds all "stale" (large critical/idle counts) · notes `state.notes[]` rendered as "ⓘ …".
* **Overnight rollover**: after 16:01 ET (Mon–Thu) and Sunday 18:00 until 05:30 the VM pushes `tick.overnight.on=true` (30 s cadence), `cap.overnight=true`, `session:"overnight"`, `target_session` = next trading day, label "OVERNIGHT · next-session 0DTE YYYY-MM-DD"; spots come from Robinhood 24/5 (`src:"rh-24_5"`) or "ITM frozen at 20:00". `OvernightWatch` panel renders only while `on` (notes e.g. `type:"call_wall_touch"`, `level`, `spot`, `text`; type vocabulary not audited). Ladder baselines switch to `snaps.first/close` (gchange.ts:112). The 0DTE expiry **changes at the rollover**: after 16:00 ET `liveGrid` switches `today` to the next trading day (itm.ts:72-76) so ladders reset; do not diff across the boundary. Fixtures: `SYNTHETIC_api_tick_SPY_overnight.json` (synthetic wrapper; real overnight caps are only produced on the VM).
* **Closed-market / pre-market semantics**: PRE 04:00–09:30, RTH 09:30–**16:15**, AH 16:15–20:00 (market.ts:54-61). Holidays list covers through 2027-12-24; early-close days (`EARLY_CLOSE` 2026-12-24 13:00) are used only by gmap, not by `sessionOf`.

## 2. Gamma Map (`/map`, `components/GammaMap.tsx`, `GammaLadder.tsx`)
* Data: `GmapResponse` (levels, touch odds, ladder text, flip regime, trail/drift, heat) + live ladder from `tick.cap`/`hist`. Controls: Columns ("Raw | Δ-adj" or "Open | 1h | Now"), Range ±2 %/±4 %, Gamma change ("Net 5m", "Since open", "Since close", "Off").
* **Ladder row** (descending strikes): strike + badges K/C/F/G · column 1 Raw $Γ (`cg`) with ▲/▼ % and $ · column 2 Δ-adj $Γ with change · right column touch %; spot row "▶ 724.77", flip row "Flip 719.03"; heat colouring by |v|/column max; top + = cyan fill, top − = red outline; footer net rows. Models: `GammaStrikeRow, GammaMarkers` (parity-verified).
* KPIs: 0DTE ATM IV (`iv, iv_straddle, T_min, iv_src`), expected move, ATR5, King drift, flip regime text.
* **States**: skeleton · "Gamma map unavailable: …" (502/400) · `next_session=true` banner "Market closed: the heatmap shows the {session} session; levels and touch odds are for the next 0DTE session ({ref_day})" · "Waiting for the live 0DTE capture for SYM…" (no `cap.chart`) · "Net change needs a few captures from this page…" (empty baseline) · `iv_stale` (pre-open) · "capture Ns ago" amber > 20 s.

## 3. Signals (`/signals` → `playbook/page.tsx`; `Playbook.tsx`, `Signals.tsx`)
* Keys `playbook` ({session, mode, config, computed_at, live{signals,bias_logs}, replay, scorecard}) and `meta`; segmented live / replay / detector (`signals` = {signals[], replay[]}). Signal card fields: symbol, title, type, mode (momentum/fade), types[], conflict[], plan{dir,…}, t, session, confidence; bias log per symbol. Modal per signal. Refresh 60 s / 300 s. States: empty list text / "Nothing published yet" (exact strings not audited; Phase 2).

## 4. Trades (`/trades`)
* `trades_open.open[]` (OpenTradeRow) overlaid with live `tick.trades` (mark, pnl, age badge) · `trades_closed.closed[]` (ClosedTradeRow) + `metrics` (REAL vs MODELLED, `_1c` = one-contract P&L, no partials) + segments filter (posted / shadow / brief / journaled / other; Index universe default; last 30 days) · CSV export · StateChip. Refresh 30 s / 300 s. States: skeleton, "No trades", open-trade stale mark (`mark_age_s`), `published_at` old.

## 5. Shadows (`/shadows`, `Shadows.tsx`)
* `shadows` / `shadows_<seg>` keys: `generated_at, today, note, live_baseline, exit_profiles, exits[], entries[], entries_error, stale_skip{threshold_min,open[],…}, strategies, filters, trades[]`. Read-only in the app. The web also has **swap** buttons (`SwapModal` → `POST /api/strategy/swap`) which change the live box strategy — **excluded from iOS Phase 3** unless Skeleton explicitly asks (OPEN_QUESTIONS #9). States: "If this stays empty, the box has not published the shadows payload yet", "No signals yet — collecting since …", entries_error banner, pending/failed swap banner (GET only).

## 6. UOA (`/uoa`) — `uoa`: `generated_at, today, note, status{}, as_run{}, profiles[], today_stats{}, by_symbol[], by_day[], open[], trades[]` (trade rows carry `data:"real"|"modelled"`). 60 s / 300 s. Empty text mentions `python -m gamma.publish uoa`.
## 7. P&L (`/pnl`) — `meta, trades_closed`; KPIs, equity chart (`EquityChart`), segment filter, label map (posted/shadow/brief/journaled/other). States: skeleton, "No trades".
## 8. Learning (`/learning`) — sub-tabs scorecard / journal / learning / findings / observations / brief; `docs` = {brief{md,…}, briefs[], findings, observations, learning} (markdown, images stripped); `journal` = {ideas[], score_by_type[], score_by_source[], score_by_symbol[], overall[], replay_score_by_type[], replay_note}. "Nothing published yet." for empty markdown. iOS: render markdown natively (AttributedString / a markdown view); strip `![](box path)` like the web.
## 9. Research (`/research`) — `research` {`generated_at, version, available, disabled?, X{}, x_ratio{}, n_days, days[], coverage{}, early_warning[], raw_vs_da[], library{}, model{}, findings[], leadlag_forward[], leadlag_curves{}, by_bucket[], live_today{}`}. States: "Research publishing is switched off (research.publish.enabled)", "No research bundle…", "No live scores yet today. They start at the next regular session (recorder 09:30–16:00 ET)". 120 s / 600 s.
## 10. Belief (`/belief`) — `belief`, `landing_zones`, `defense` (each {shadow, t_ms, available, syms{}}), `hypotheses` {recent[], rollup{}, learning{}, review{}, gameplan{}, review_hist{}}, `t226_status` {tradier (status string: "ok" | "idle…" | "disabled (fallback active)"), llm, flow_budget{used,max}, t_ms}. States: placeholder "No … yet — the feed service runs inside livepush during the session (Mon–Fri 08:30–16:15 ET). Weekends and pre-open show this placeholder.", "No promotion candidates yet", "No families have been early-killed yet", "No rollup yet". 30 s / 300 s.
## 11. Review (`/review`) — `hypotheses.review`, `gameplan`, `review_hist`, `belief`; states "No self-review on file yet…", "No game plan on file yet…" (nightly job, after the close); game plan labelled WEAK PRIOR (decays ~30 min of RTH).
## 12. Book (`/book`) — `strategy_book` {schema, built, shadow, apply_live, day, rules, grid, extension, regimes, seal, forward_sessions[], registered, ready_for_review[], calibration, audit[], audit_counts, questions[], execution, graded[], changes[], proposals, questions_tonight[], …}. States: "No strategy book published yet. It is built by the nightly job after the close.", "No variant has beaten the live sniper here yet." 300 s.
## 13. Context (`/context`, `ContextLayers.tsx`) — `ctx` {generated_at, schema, display_only, zones{}, implied{}, closing{}, constituents{}, activity{}, ratios{}, notes{}, gex_refresh{}}. Fast key (15 s / 60 s). States: skeleton + "Waiting for the first `ctx` publish from the leader.", "No mapped levels yet.", band legend. Display-only (`display_only:true`).

## Cross-tab UI-state checklist for the iOS app
| State | Trigger (exact) | Treatment |
|---|---|---|
| Empty | key null / `{error}` / `tick:null` | per-tab placeholder text above; never crash on null |
| Stale (live) | tick age > 30 s (`AgeBadge` red), `lag > 30` | red chip, keep last values dimmed |
| Stale (box) | `state.mode=="live"` & capture > 15 min | banner "Box data is more than 15 minutes old…" |
| Closed market | `sessionOf==CLOSED` or `state.mode=="close"` | "MARKET CLOSED", poll 30 s / 300 s, show last close |
| Pre/After hours | PRE 04:00–09:30, AH 16:15–20:00 | chip PRE-MARKET / AFTER HOURS |
| Overnight rollover | `tick.overnight.on` | "ON" chip + target-session label, 45/90 s staleness, baselines reset |
| Leader down | `leader==null` in RTH / `error` / `quota` | LeaderChip states |
| Unauthorized | 401 | re-login with Keychain password, replay once |
| Offline | URLError | banner, exponential back-off to 30 s |
