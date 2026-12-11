# API_BRIDGE_SPEC — Neutro Gamma → native SwiftUI (Phase 1)

Audited read-only, 2026-12-08/09. Sources: `/workspace/gamma-dashboard` (Next.js 16, Vercel), `/workspace/gamma` (box/VM publishers),
`/workspace/itm_skill.md`. Public live checks: `GET /api/health` → 200, `GET /api/tick` unauthenticated → 401 `{"error":"unauthorized"}`.
Secrets are referenced by NAME only (ITM_API_KEY, INGEST_SECRET, AUTH_SECRET, DASHBOARD_PASSWORD, TRADIER_API_TOKEN). No value was read.
Verification legend: **[V]** verified by running the real code/data, **[R]** read from code only, **[?]** not verifiable here (see OPEN_QUESTIONS.md).

## 1. Data flow (first principles)

```
ITMatrixHQ (REST, key ITM_API_KEY, 300 req/min per ACCOUNT)      Tradier (WebSocket 1 session/token + REST, TRADIER_API_TOKEN)
   │  ▲ gamma/client.py (240/min target, priority tiers)              │  box/VM only: option marks/fills (gamma/tradier*.py)
   ▼  │                                                                ▼
 box / Oracle VM (watcher + livepush.py + publish.py + overnight.py)  ──── POST (Bearer INGEST_SECRET, gzip) ────┐
   │ every 1 s RTH / 10 s off: build_tick + build_cap (livepush.py:587,249)                                       ▼
   └──────────────────────────────────────────────────────────►  Vercel app  /api/tick  /api/ingest  /api/failover
                                                                  ├─ memory (per instance) + Upstash Redis (prefix ng:, gzip+base64, 1 MSET/MGET)
 Vercel server also calls ITMatrix directly (ITM_API_KEY) ONLY in /api/live/[sym] and /api/gmap/[sym]
   ▲ cookie ng_session (HMAC, 30 d)
 Browser today  /  iOS app tomorrow
```

Facts that decide the architecture: (1) the box owns every number that is not a pure function of one ITM grid (trades, marks, feed health, hist snapshots, scans, journal, research); only the Vercel app exposes them. (2) ITMatrix allowance is **shared** by the VM, the box and Vercel (account-wide 300/min, client.py:21). (3) Tradier allows one market-data session per token and is held by the box/VM stream; it never reaches Vercel or a client.

## 2. Authentication

| item | value |
|---|---|
| Login | `POST /api/login` body `{"password": "..."}` (JSON) or form field `password` → 200 `{"ok":true}` + `Set-Cookie: ng_session=v1.<exp>.<hmac>; HttpOnly; Secure; SameSite=Lax; Path=/; Max-Age=2592000` (30 d) [R lib/auth.ts:3-21, app/api/login/route.ts]. Wrong/empty password → **401 `{"error":"Wrong password"}` after an 800 ms delay** (do not retry-loop). 500 `{"error":"Login is not configured"}` if DASHBOARD_PASSWORD missing. |
| Logout | `POST /api/logout` clears the cookie. |
| Every data route | cookie required, else **401 `{"error":"unauthorized"}`** (live-checked [V]). iOS: on 401 re-login once with the Keychain password, then replay. |
| Publisher routes | `Authorization: Bearer <INGEST_SECRET>` — `/api/ingest`, `/api/tick` (POST), `/api/failover`, `/api/strategy/ack`, `/api/strategy/pending`. **Never used or shipped by the app.** |

## 3. Vercel routes (request / response)

Fixture names refer to `fixtures/` (provenance in `fixtures/README.md`). All JSON, UTF-8. All data routes send `Cache-Control: private, no-store` except `/api/data` (`private, max-age=0, must-revalidate` + ETag).

### 3.1 GET /api/tick?sym=SPY&cap=<ms>[&hist=<ms>] — the 2-second live channel [R app/api/tick/route.ts:70-104]
* `sym` ^[A-Z]{1,6}$ (else 400 `{"error":"bad sym"}`). `cap` = newest `captured_at` the client already holds (0 if none): when the server's cap is not newer, **the `cap` key is omitted** (route sets it `undefined`, line 101) — decode as optional. `hist` present ⇒ client wants the 0DTE session history; returned only when newer than the given stamp.
* Response `TickResponse`: `{ tick, cap?, hist?, src: "mem"|"redis", server_ts, received_at }`. `tick` is `null` when the store is empty (`api_tick_empty.json`). Store failure with no tick in memory → **503 `{"error":"store: …"}`**.
* `tick` [livepush.py:587-644]: `ts` (box ms), `et` ("15:54:55" box wall clock), `session` (ISO day), `spots{SYM:{p,chg,t,src}}` (SPY QQQ IWM [+open-trade symbols]; `chg` is usually null for `src:"capture"`), `vix`, `trades[]` (open paper trades, see Models `TickTrade`), `open_n/open_pnl/posted_n/posted_pnl`, `feeds{items[[feed,sym,age_s,stale,limit_s,crit]],stale_n,other_n,written_age_s,fastq{}}`, `caps{SYM:captured_at}`, `cadence_s`, `itm{n,peer,srv,target,limit,by,prio}`, `gex_live`, `hist_t`, `overnight{on,target_session,label,notes[],syms{}}` (only while the VM overnight service pushes).
* `cap` [livepush.py:249-292] = `Capture` (symbol, captured_at, spot, net_gex, net_da, flip, flip_src, z_expiry, z_n, n, gamma_scope:"0dte", ctx_all{net,flip}, note, chart[±4% strikes: k,gex,da,gex0,da0,coi,poi], levels{all,0dte:{call_wall,put_wall}}, tl{t,spot,net,flip,cw,pw}, heat{t,spot,col{strike:[gexM,daM]}}). Overnight caps add `session:"overnight", target_session, overnight:true, label`.
* `hist` [livepush.py SessionHist 346-583]: `{t,sym,day,step_s:300,strikes[],cols[{t,spot,g[$M|null]}],snaps{open,first,close,h1,m5:{t,spot,net,net_da,rows{strike:[raw,da]}}}}` — ±3.5% strikes, 1 column / 5 min, pushed ≤ 1/min (HIST_PUSH_S).
* Fixtures: `api_tick_SPY, _QQQ, _SPY_cap_already_have, _empty, _SPY_with_hist, _SPY_with_open_position, SYNTHETIC_api_tick_SPY_overnight, SYNTHETIC_scenario_spec_snapshot_SPY`.
* **Cadence**: browser polls every `POLL_MS=2000` inside the "dash window" (weekdays 07:00–17:00 ET, market.ts:35 `DASH_WIN`) else `OFF_MS=30000` (live.ts:8-9,72); failure back-off `min(base·2^fails, 30 s)` (live.ts:73); **paused when the tab is hidden** (live.ts:38). The box pushes ≤1/s (EVERY_S=1.0 RTH, 10 s off-hours, 15 s heartbeat, spot-only change ≤1/2 s: livepush.py:44-49). Server memory serves GETs with zero Redis commands; cross-instance copy refreshed ≤ every 0.9 s (tick/route.ts:12-20).

### 3.2 GET /api/data?keys=a,b,c — store snapshot, ETag [R app/api/data/route.ts]
* ≤ 8 keys (silently truncated), each must match `validKey` else 400 `{"error":"bad keys"}`. Response `{ "<key>": {data, published_at, received_at, schema} | null | {error} }`. `ETag` = sha1 over `key:published_at:data.generated_at|today`; send `If-None-Match` → **304** empty body. Fixtures `data_*.json` are full responses for one key each.
* Keys (all produced by box `publish.py` / failover leader, not by Vercel): `meta, state/{SPY,QQQ,IWM}, bars/{SYM}, scan, playbook, signals, journal, docs, trades_open, trades_closed, shadows, shadows_<seg>, uoa, research, belief, landing_zones, defense, hypotheses, t226_status, strategy_book, ctx`. Types for the ones the app needs first are in Models.swift (`MetaPayload, TradesOpenPayload, TradesClosedPayload, BarsPayload, StatePayload, ScanPayload`); the rest decode as `JSONValue` until their tab is built (Phase 2).
* Web cadence: `useData(keys, rthMs, offMs)` (lib/useData.ts:55) — RTH (09:30–16:15 ET) vs off. See TABS_INVENTORY for each tab. SWR also revalidates on focus and dedupes for 4 s; 15 s retry on error.

### 3.3 GET /api/gmap/{SYM} — Gamma Map engine [R lib/gmap.ts, app/api/gmap/[sym]/route.ts]
* Response `GmapResponse` (`api_gmap_SPY.json` [V recomputed with the real TS code over the recorded ITM grid]): session/ref_day/next_session/open_ms/close_ms, spot, captured_at, net_gex, regime, map:"0dte", iv, iv_straddle, iv_touch, touch_lambda, T_min, em_1sd, atr5, `levels{flip,king,gate,floor,ceiling}`, king_g, gate, nodes[[k,g]], `touch[{name,level,dist,touch,close_beyond}]`, ladder{down,up,text}, flip_regime{atr,pts,side,label,text}, am, drift, king_drift, trail[], heat{strikes,times,spot,gex}, notes[].
* Server caches: result 15 s per Vercel instance (gmap.ts:112), ITM chain 30 s (:78), 5-min bars 120 s (:101), history windows 60 s until complete (:36-39). **Zero Redis commands.** Web refresh: `20 s` inside the dash window, `300 s` otherwise (GammaMap.tsx:213).
* ITM calls per cold build: /v2/gex/{sym}/history (top=120 then 60 fallback, by_expiry), /v2/chain/{sym} (±1.5% strikes, 0DTE expiry), /v2/stocks/{sym}/bars?tf=5m, plus the 3-call liveGrid (§3.4). Non-index symbol → 400 `{error:"index ETFs only (SPY, QQQ, IWM)"}`; ITM/build failure → **502** `{error}`; `maxDuration=30` s [R].

### 3.4 GET /api/live/{SYM}[?since=<ms>] — live ITM grid fallback [R lib/itm.ts:57-119]
* Only used when the 2 s tick does not carry a covering cap (web: `useLiveGrid`, RTH only, `refreshInterval:0`, useData.ts:71). Response `LiveGridResponse` (`api_live_SPY.json` [V]). 30 s memo per instance, refreshed after 8 s when `since` is newer than the memo (itm.ts:60-61) ⇒ ≤ 3 ITM calls per 8 s per symbol.
* ITM calls: `GET /v2/gex/{sym}/grid?top=1`, `GET /v2/gex/{sym}/grid?by_expiry=true`, `GET /v2/symbols/{sym}/spot` (the last is optional). Strikes arrive in milli-dollars (÷1000, itm.ts:81).

### 3.5 GET /api/leader — failover chip [R app/api/leader/route.ts]
* `{leader:"vm"|"box"|null, epoch, ttl_ms (-2 = no lock, -1 = quota), want, state_age_s, quota?, error?, at}` (fixtures `api_leader_*.json`). Server cache 30 s; web polls 60 s while visible (LeaderChip.tsx). 503 with `{leader:null,error}` when Redis is down. Chip states: gold VM leads · amber box leads · red "no leader" during RTH · "leader · idle" off-hours · "◆ VM leads · store capped" when `quota`.

### 3.6 GET /api/health — public probe [V live]
`{"ok":true,"configured":{"password":true,"auth_secret":true,"ingest_secret":true,"itm_key":true,"store":"redis","redis":true}}` — booleans only. Use for the app's "server reachable" check (no auth, no quota use beyond one invocation).

### 3.7 Strategy-swap routes — NOT for the app
`GET /api/strategy/swap` (cookie) → `{pending: SwapCmd|null}` is safe to read. `POST /api/strategy/swap` **queues a live strategy change on the trading box** (exit profile / entry method / setup promote-demote). `/api/strategy/ack|pending` are box-only. The Phase-3 app must be read-only here (decision for Skeleton in OPEN_QUESTIONS #9).

### 3.8 Publisher routes (documentation only)
`POST /api/ingest` (≤ 40 items, ≤ 8 MB, one MSET), `POST /api/tick` (box ticks), `POST /api/failover` (leader lock, Lua), see source headers.

## 4. Upstream calls (who calls what, how often)

| Upstream | Caller | Endpoint / use | Rate / budget |
|---|---|---|---|
| ITMatrixHQ `https://api.itmatrixhq.com` Bearer ITM_API_KEY | Vercel `/api/live` | `/v2/gex/{s}/grid` ×2, `/v2/symbols/{s}/spot` | ≤ 3 per 8–30 s per symbol per instance |
| | Vercel `/api/gmap` | `/v2/gex/{s}/history`, `/v2/chain/{s}`, `/v2/stocks/{s}/bars` (+ live grid) | cached 15/30/60/120 s |
| | box + VM (`gamma/client.py`) | gex grids (0DTE feed ≈ every 5 s per symbol), chains, bars | **account limit 300 / rolling 60 s** (client.py:21 TOTAL_PER_MIN, verified 2026-11-19 live probe); target 240 (client.py:42), priority caps {0:240,1:220,2:190,3:150} (:43), account guard 240 (:96); 429 honours Retry-After; the other host's usage is shared through the failover hash (itm_sync) |
| Tradier (REST + 1 WebSocket stream, TRADIER_API_TOKEN) | box/VM only (`gamma/tradier.py`, `tradier_stream.py`) | real-time option quotes for fills/marks (tradier.py:1-12: "primary live source", t293u) | one stream session per token; REST ≈ 110–120/min measured in the earlier audit **[?] re-measure before relying**. The dashboard only shows `t226_status.tradier` (status string). **The app must never call Tradier.** |
| Upstash Redis | Vercel store | `ng:*` keys | free plan 500 K commands/month (tick/route.ts:9, failover/route.ts t192) — a quota fail-safe keeps the VM leading |
| Vercel Hobby | all routes | invocations | 1 M / month (live.ts:8, tick/route.ts:13) |

**The "ITM 57/240/min" chip**: `tick.itm.n + tick.itm.peer` over `tick.itm.target`; `n` = requests by the publishing host in the last 60 s, `peer` = the other host (null when its report is stale), refreshed every 5 s and excluded from the push hash (livepush.py:646-658). Chip turns amber at ≥ 90 % of target (Live.tsx:77). `limit` (300) and `srv` (server's own `x-ratelimit-remaining` view) are in the tooltip.

**Feed health "13 critical · 89 idle"**: `tick.feeds.stale_n` = stale feeds classed critical by `feedclass.classify`, `other_n` = stale on-demand feeds "not needed right now" (livepush.py:175-200); chip = `(stale_n ?? metaCrit) + barFileGaps` critical and `other_n ?? meta.other_stale_n` idle (Dashboard.tsx:421-436). In the recorded Dec-8 close tick this evaluates to 14 critical · 89 idle [V] (TelemetryHeader.feedLabel). Off-hours every feed ages past its limit, so the numbers are large by design.

**Capture timestamps & the lag**: three distinct clocks, do not conflate:
1. `cap.captured_at` = ITMatrix capture time (ms) → "capture 3:54:54 PM ET · 8s ago" (`etTime(captured_at,true) · ago(...)`, Dashboard.tsx:167; ladder header "capture Ns ago", amber > 20 s, GammaLadder.tsx:140).
2. `tick.ts` = box build time. **"Ns lag" chip** = `round((max(0, server_ts − tick.ts) + (deviceNow − deviceRecvAt)) / 1000)` (live.ts:46,118-121; StatusBar.tsx:35). Colour: > 30 red, > 8 amber, else green (StatusBar.tsx:45). `recvAt` is the **device** clock at response arrival, so device↔server clock skew cancels. Implemented as `TelemetryHeader.make` [V].
3. `AgeBadge` ("updated 3s ago") uses the same age with thresholds green ≤ 5 s, amber > 5 s, red > 30 s; during overnight (`tick.overnight.on`) 45 s / 90 s (Live.tsx:15-23).

## 5. Formulas exactly as coded

All gamma numbers are **0DTE-only** since t274: `GAMMA_SCOPE="0dte"` (itm.ts:53) / `gscope.apply` (gscope.py:98-125). Per-strike `gex` and `delta_adj` are **supplied by ITMatrix** (units and dealer-sign convention are the vendor's: [?] OPEN_QUESTIONS #1); the app and web only sum and compare them.

| Quantity | Definition as coded | file:line |
|---|---|---|
| Strike | ITM `strike` is in milli-dollars → `k = strike/1000` | itm.ts:81 |
| DTE bucket | `dte = tradingDaysBetween(refDay, expiry)`; `dte==0` → 0DTE, `≤5` → 1-5DTE | itm.ts:82,86; market.ts:40 |
| **Net GEX** (hero "0DTE net GEX") | `Σ_k gex0(k)` over the 0DTE expiry; box: `Σ z[k].gex` | itm.ts:94-98; gscope.py:119 (0DTE sum); livepush.py:272 (cap.net_gex = rec.net) |
| **Net DAG** ("0DTE net DAG") | `Σ_k da0(k)` with `da = delta_adj` | itm.ts:99; livepush.py:273 (`sum(r["da"])`) |
| DEX | **No DEX quantity exists in code.** "DAG" = delta-adjusted gamma (`da`). | OPEN_QUESTIONS #2 |
| Regime (hero) | `net_gex > 0 ? "positive gamma" : "negative gamma"` (zero/null ⇒ negative) | itm.ts:113; Dashboard.tsx:89 |
| Regime (Gamma Map "flip_regime") | side of the flip: `fa=(S−flip)/ATR`; `|fa|<0.5⇒"pinned / slow"`, below & `|fa|≥2⇒"fast market"`, below ⇒"negative gamma", above ⇒"positive gamma" | maptools.ts:58-65 |
| **Zero gamma / Flip — (a) cumulative** | sort by strike; running `cum`; where sign changes: `x = prev + (k − prev)·|cum| / (|cum| + |cum_new|)`; keep the crossing nearest spot within `maxd = 5 %·S` | maptools.ts:99-111; itm.ts:37-49; livepush.py:229-238; gscope.py:79-95 (no distance cap) |
| Flip — (b) re-priced | each strike's gex ÷ (BS-gamma(S,K,iv,T)·S²), re-evaluated at spots `S(1+i·0.0005)` for `i∈[−100,100]` with one ATM IV, `T ≥ 15 min`, same interpolation | maptools.ts:135-153; gmap.ts:149 |
| Which flip is shown where | Hero card "0DTE zero gamma" = `state.zero_gamma` (Dashboard.tsx:79,198) · ladder "Flip" marker = `repricedFlip ?? levelsOf.flip` (GammaLadder.tsx:88) · chart marker `cap.flip` (Dashboard.tsx:80) · Gamma Map `levels.flip = repriced ?? cumulative ?? live cum_flip` (gmap.ts:150-151) | |
| **King Node** (hero card) | window `±1.5·EM` (EM = implied-move straddle, fallback `1.2 %·S`); map = 0DTE if its share of `|gex|` in window > 0.5; top by `|gex|`; `prominence = |top|/max(|2nd|,1)` | gamma.ts:10-27 |
| King (ladder "K", Gamma Map) | max `|gex|` within `win = 1.5·EM` (EM = straddle ?? em_1sd ?? 0.8 %·S) | maptools.ts:117-119; GammaLadder.tsx:79-81 |
| **Call/Put Wall** (cap.levels) | within ±5 % of spot: largest positive `gex` / most negative `gex` | itm.ts:27-35; livepush.py:241 |
| Call/Put wall (tl.cw / tl.pw timeline) | strictly above (≤ +3 %) max positive / strictly below (≥ −3 %) min negative | livepush.py:266-269 |
| Ceiling / Floor ("C"/"F") | within ±3 %: most positive above spot / most negative below spot | maptools.ts:120-123 |
| Gate ("G") | nearest-to-spot node strictly between spot and King with `|g| ≥ 0.35·|King g|`; nodes = strikes within ±3.5 EM with `|g| ≥ 4 %` of window `Σ|g|` | maptools.ts:48-56; GammaLadder.tsx:82-85 |
| Ladder badges | tags appended in order K, C, F, G ⇒ "KF" = King+Floor stacked | GammaLadder.tsx:91 |
| **Touch odds** (ladder right column) | `min(1, 2·(1 − N(|ln(L/S)| / (σ√T))))`, `N` via A&S 7.1.26; `σ = iv_touch ?? iv` with `iv_touch = sqrt(λ(t)·V/T)`, `V` = total variance solving BS-straddle(S,K,V)=ATM straddle mid by bisection, `λ(t)` ∈ {0.97 <10:30, 0.85 <12:30, 0.75 after}; `T = (close_ms − now)/1000/31 536 000` | maptools.ts:14-23,33-43; gmap.ts:134-136; GammaLadder.tsx:86-87,217 |
| **% / $ change between scans** | `a=|base|, b=|now|`; both < floor ⇒ none; `a<floor⇒ "new" (usd=b−a)`; `pct=(b−a)/a`; sign change & `b≥floor⇒"flip" (usd = now−base)`; else `|pct|<0.5 %⇒flat`, up/down with `usd=b−a`. Floor = `max($20 000, 1 %·max|baseline| of the column)` | gchange.ts:42,46-54; changesFor :129-140 |
| Delta text | "▲ +65%", "▼ −45%", "NEW", "⇄ flip", "· 0%"; `>999%` cap; ≥10 % integer else one decimal; $ part `cg(usd)` prefixed "+" when ≥ 0, omitted when flat | gchange.ts:56-64; GammaLadder.tsx:213 |
| Compact number ("cg") | ≥1e9 "x.xxB", ≥1e6 "x.xxM", ≥1e3 grouped integer, <0.5 → "0"; minus is U+2212 | GammaLadder.tsx:20-27 |
| Baseline for deltas | "Net 5m": this session's own ring of captures nearest `now−5 min` (±60 s) else VM `hist.snaps.m5`; "Since open": VM `snaps.open` (≥09:30) or `first/close` pre-open/overnight; "Since close": `snaps.close`; VM snaps used only when `hist.day == cap.z_expiry` | gchange.ts:75-135; GammaLadder.tsx:128-131 |
| Money / px / sgn | `+$248M`, `−$2.48B`; `724.70`; `−1.31` (U+2212) | fmt.ts:1-18 |

**Verification** [V]: (1) real TS `levelsOf/cumFlip/calcChange/touchProb` vs the Swift port on the Dec-8 close capture + m5 baseline: **29/29 ladder rows identical** (badges, ▲▼ text, $ deltas, touch %) — `_work/tsh/harness/ladder_parity.mjs` vs `_work/swifttest2`; (2) TS `cumFlip` on the recorded ITM grid = 719.0286 = the archive's flip 719.029; (3) Swift `cumFlip` on the tick chart (rounded ints) = 719.03 ±0.1 and on the live grid = `cum_flip` ±0.02; (4) Swift `touchProb` = gmap's King touch ±0.02.

## 6. Recommended NetworkClient: ONE route — the existing Vercel API (cookie session)

`NetworkClient.swift` (compiles with Models.swift) implements `NeutroAPI`: `health, login, logout, tick, store(keys), gmap, liveGrid, leader` with `URLSession` + `HTTPCookieStorage`, ETag on `/api/data`, typed errors (`.unauthorized→re-login, .notModified, .offline`).

**Why not direct Tradier / ITM from the phone (first principles):**
1. **Key exposure.** A shipped binary or a Keychain item on a phone turns ITM_API_KEY / TRADIER_API_TOKEN into recoverable secrets (jailbreak, proxy, backup). Through Vercel the app holds only the dashboard password (Keychain) and a 30-day revocable cookie. Rotating a leaked cookie is trivial; rotating the ITM key breaks the VM, the box and the web at once.
2. **Rate limits are account-wide and already ~80 % spent.** The 300/min ITM allowance is shared by VM + box + Vercel; the box targets 240/min (57 in the sampled tick, bursts higher). A phone polling the grid directly adds an uncoordinated 4th consumer with no view of `itm_sync`, and each extra device multiplies it. Via `/api/tick` the phone costs **zero** ITM calls; via `/api/gmap` it shares the 15 s server cache.
3. **Tradier is single-session.** One WebSocket per token is held by the VM stream; a phone connecting would evict it and silently break fills/marks. Tradier data the user sees (marks) already arrives in `tick.trades[].mark` via the box.
4. **Logic duplication.** 0DTE scoping, feed classification, hist snapshots, trades, shadows and journal exist only on the box/Vercel. A direct client would re-implement gscope/livepush/gmap (≈ 3 000 lines) and drift. The web and iOS then disagree. The Swift helpers in Models.swift are display-side ports that are parity-tested against the TS originals; the *engine* stays server-side.
5. **Cost is the one real constraint on this route**: Vercel Hobby = 1 M invocations/month. One device polling `/api/tick` every 2 s for the 10 h dash window = 18 000 calls/day ≈ **378 000/month** (21 trading days) — ~38 % of the cap per device, on top of the web tabs. Mitigation in the client (all reversible, no server change): foreground-only polling (stop on `scenePhase != .active`), 2 s only on the Live Map/Gamma tabs, ≥ 5 s elsewhere, 30 s off-window (as the web), back-off on errors, share one poller for all screens, send `cap=`/`hist=` to keep bodies tiny. Server-side relief (`/api/tick` already memory-served) is Phase 3+ work if Skeleton wants several devices.

**Fallback (not recommended)**: only a read-only ITM proxy is ever acceptable client-side, and it must still live on Vercel. Direct Tradier: no.

## 7. Open items affecting the spec
See `OPEN_QUESTIONS.md` — the spec's "722.45 / +1.31 / 728.37" snapshot is not reproducible from any capture on the box; vendor gex units; DEX; three "flip"s; `prior_close_spot` reliability; 07:00 vs 08:00 vs 09:30 window definitions; early-close days are not modelled in `sessionOf`.
