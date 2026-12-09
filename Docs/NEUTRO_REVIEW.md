# NEUTRO_REVIEW: iOS Phase 1 data contract vs the backend (read-only)

Neutro, 2026-12-08 ~22:10 ET. Read-only: no dashboard or watcher code changed. Sources: box /workspace/gamma, VM oracle-a1:/workspace/gamma (overnight store, dash_base, ITM grid/chain archives), /workspace/gamma-dashboard.
Secrets: none read or printed. Line numbers are as of tonight's box copies.

Numbering: in phase1/OPEN_QUESTIONS.md the prior_close_spot finding is **item 7** (section B) and the three-flips finding is **item 10** (section C). Item 2 there is "DAG/DEX". Below I use the task's labels ("OQ prior-close", "OQ three flips").

---

## 1. Formulas vs the backend

Scope check: the 0DTE-only scope is in force on both sides (gamma/watch_config.json gamma.expiry_scope = "0dte"; gscope.py:25-27; dashboard lib/itm.ts:53). ITMatrix is the gamma source for every gamma number below.

| Quantity | Spec (API_BRIDGE_SPEC §5) | What the code does | Verdict |
|---|---|---|---|
| Net GEX | Σ 0DTE gex (itm.ts:94-98; gscope.py:119; livepush.py:272) | Same. Box: gscope.apply sets strikes := z (0DTE rows) and net := Σ z gex (gscope.py:104-119). Live grid: itm.ts:91-98. | **Correct** |
| Net DAG | Σ da0, da = ITM delta_adj (itm.ts:99; livepush.py:273) | Same: livepush.py:273 sums row da; under 0DTE scope row da is the 0DTE da. No DEX exists. | **Correct** |
| Units / sign | "[?] vendor units" (OQ item 14) | levels.py:3-5 documents the ITM convention: "GEX in dollars of dealer hedging per $1 underlying move, calls positive / puts negative (standard 'dealers long calls, short puts')". | **Spec gap**: cite levels.py:3-5; confirm against ITM docs before labelling units in the app. |
| Flip interpolation (cumulative) | x = prev + (k−prev)·\|cum\|/(\|cum\|+\|cum_new\|), crossing nearest spot within 5 %·S | Identical in livepush.py:229-238, itm.ts:37-49, maptools.ts:99-111, levels.cumulative_flips (levels.py:17-28). gscope.zero_gamma (gscope.py:79-95) is the same formula with **no** 5 % cap. | **Correct**; OQ item 11 (no cap in gscope) confirmed. |
| King Node | hero: ±1.5·EM, 0DTE if share > 0.5 (gamma.ts:10-27); ladder: max \|gex\| within 1.5·EM (maptools.ts:117-119) | Hero dashboard: Dashboard.tsx:78 uses lib/gamma kingNode (gamma.ts:10-27) on cap.chart (±4 % window, livepush.py:280). Box publish._king_node forces 0DTE when scope is 0DTE (publish.py:417). Overnight notes use ±5 % (overnight.py:99-102). | **Correct**, with one caveat: hero King is computed only from the ±4 % chart rows, so a node outside ±4 % can never be King (irrelevant near spot). |
| Call / put wall | ±5 % largest positive / most negative | livepush._walls pct=0.05 (livepush.py:241-247); itm.ts:27-35; levels.levels_map (levels.py:31-58). | **Correct** |
| tl.cw / tl.pw, Ceiling / Floor | +3 %/−3 % | livepush.py:266-269 (strictly above / below spot); maptools.ts:120-123. | **Correct** |
| Lag | tick lag = round((max(0, server_ts − tick.ts) + (deviceNow − recvAt))/1000) | live.ts:51 (ageAtRecv) and live.ts:118-121 (tickAgeMs); StatusBar.tsx:34-35; colours >30 red, >8 amber (StatusBar.tsx:45). | **Correct**. Separate: capture age (cap.captured_at) and AgeBadge (Live.tsx:16-23; overnight thresholds 45/90 s at :22-23). |

Other spec checks:
- Overnight service: poll ~5 s, store every 60 s (overnight.py:59), dashboard push every 30 s after 17:00 (overnight.py:474-483). So overnight the dashboard cannot be sub-5 s; the source itself updates every ~30 s.
- Latent issue (not in spec): the overnight **store** drops the in-memory "z" map and "gamma_scope" marker (overnight.py:404-407). Re-running livepush.build_cap on a stored overnight record makes gscope.apply (gscope.py:98-125) rebuild an **empty** 0DTE map (net 0, no chart, no walls). The live dashboard is unaffected (it pushes from memory). Any replay/backfill that reads data/overnight/*.jsonl.gz and calls build_cap would get empty maps. Fix (describe only): store "z" and "gamma_scope" too, or treat a stored overnight record as already 0DTE.
- Data quality: several overnight ITM spot readings jump to ~727-728 while Robinhood 24_5 bars stay ~721-722 (e.g. stored caps 21:00:03 and 21:02:14 spot 745.15, 21:11:59 728.58, 21:20:43 727.39; RH 24_5 bars at those minutes 722.4, 722.5, 722.25, 721.81). The 21:15:16 capture itself agrees with RH (722.45). Worth a separate look; not fixed here.

## 2. Should iOS go through the Vercel routes with cookie auth?

Facts:
- Every data route requires the ng_session cookie (app/api/tick/route.ts:71, app/api/data/route.ts:19, app/api/gmap/[sym]/route.ts:10, app/api/live/[sym]/route.ts:7, app/api/leader/route.ts:14). Bearer auth exists only on publisher routes and checks INGEST_SECRET (tick POST :31, ingest :14/:47, failover :66, strategy ack/pending :8).
- The cookie is a stateless HMAC "v1.<exp>.<sig>", 30 days (lib/auth.ts:5, 14-21, 23-34). No per-device revocation; rotating AUTH_SECRET logs out every device and the web.
- Login: wrong password → 401 after 800 ms (app/api/login/route.ts).
- Freshness chain in RTH: ITM 0DTE grid ~5 s per symbol → livepush loop 1 s (livepush.py:43), spot-only pushes ≤ every 2 s (:44-45) → Vercel memory; cross-instance Redis copy refreshed ≤0.9 s (tick/route.ts:16) → browser polls every 2 s (live.ts:8). Typical end-to-end is a few seconds; the gamma capture itself is the ~5 s term. Overnight pushes are every 30 s (above).

Assessment:
- **Security**: going through Vercel keeps ITM_API_KEY and TRADIER_API_TOKEN off the phone, and the phone costs zero ITM calls (account-wide 300/min shared by VM, box, Vercel). A direct Tradier connection from the phone would evict the VM's single stream session. Agree with the spec's §6 reasons.
- **Cookie vs token**: both are bearer credentials in practice. The cookie's weakness is that it cannot be revoked per device and is tied to the shared dashboard password kept in the Keychain for re-login. Cookie handling in URLSession is fine (HTTPCookieStorage).
- **Freshness**: auth type does not affect freshness. Polling interval and the upstream push cadence do. Never recommend slower polling.
- **Rate / cost**: Vercel Hobby 1 M invocations/month; one phone at 2 s over the 10 h dash window ≈ 378 k/month (~38 %). Upstash free 500 K commands/month; tick GETs are mostly memory-served.

**Recommendation**: use the existing Vercel routes now (Phase 1/2). As a small later server change, add a **read-only device token**: accept "Authorization: Bearer <device token>" on the GET routes only (/api/tick, /api/data, /api/gmap, /api/live, /api/leader), with a separate secret per device (e.g. a DEVICE_READ_TOKENS list) so one lost phone can be revoked without logging out the web, and never reuse INGEST_SECRET (it can write). Do not expose POST /api/strategy/swap to the app. If several devices or background refresh push the Hobby budget, consider a push channel (SSE) later; that is not needed for one device. Needs Skeleton's yes before any server change.

## 3. OQ prior-close: ITM prior_close_spot 728.08 vs Dec 7 last bar 721.05

Verified from raw data (VM archives, copied read-only):

| Session (SPY) | ITM grid prior_close_spot (every archived gex file that day) | Previous session's last Robinhood 1-min bar |
|---|---|---|
| 2026-12-04 | 738.86 (79/79 files) | 12/03 15:51 → 738.33 |
| 2026-12-07 | 739.18 (79/79) | 12/04 15:53 → 728.27 |
| 2026-12-08 | **728.08** (79/79, incl. 16:00) | 12/07 15:59 → **721.05** |

Cross-check: the Tradier SPY quote snapshot (VM logs/tradier_stream.json, SPY.prevClose) = **721.14**; high 725.8195, low 719.36 (matches the spec's H 725.82 · L 719.36). The spec's "+1.31 (+0.18 %)" = 722.45 − 721.14.
QQQ 12/08: ITM prior_close_spot 654.41 vs 12/07 bar 644.08 vs Tradier prevClose 644.16. IWM 12/08: ITM 275.80 vs bar 271.47 vs Tradier 271.44.

Conclusions:
- **The right prior close for 12/08 SPY is ≈ 721.05-721.14** (Robinhood bar / Tradier prevClose). ITM's 728.08 is wrong by ~7 pts.
- It is not a one-day glitch: on 12/07 ITM's prior_close_spot (739.18) doesn't match 12/04 (728.27) either, for SPY or QQQ. So ITM's field is not "previous regular-session close" in our sense (or is stale/mislabelled by the vendor). Root cause is upstream in ITM's field, not in our arithmetic.
- **The dashboard uses it**: publish.py:670 copies g["prior_close_spot"] into state/SYM (and meta.feed.symbols, publish.py:1217); the live grid returns it (itm.ts:110). The hero merges cap over state but keeps state's prior_close_spot when the cap has none (Dashboard.tsx:70; caps have no prior_close_spot). Hero change = live spot − prior (Dashboard.tsx:405-412, labelled "vs prior close"); symbol tabs Dashboard.tsx:141; sparkline colour Dashboard.tsx:192, 313.
- **Real bug**: on 12/08 the web hero day change for SPY was off by about −7 pts (722.45 would read −5.63 instead of +1.31), and the sparkline colour can flip.

Fix (describe only, not applied): compute prior close ourselves from the previous trading session's last regular-session bar (data/bars/SYM/<prev day>.json, already on the VM), cross-checked with Tradier prevClose; publish it as e.g. prior_close_ref and have the dashboard prefer it over ITM's prior_close_spot. Add a sanity flag when ITM's value differs by > 0.5 %. Needs Skeleton's yes (watcher/publisher change) and DesignBot (dashboard field use).

## 4. OQ three flips: three "flip" values on one screen

| # | Where shown | Field | Definition | Code |
|---|---|---|---|---|
| A | Hero KPI "0DTE zero gamma" (subtitle "re-priced profile"); chart/price/heat markers "zero γ" | state.zero_gamma | **Chain re-priced profile**: each 0DTE contract's BS gamma from its own IV and OI, dealer sign call +/put −, evaluated at 81 hypothetical spots ±5 %, zero crossing nearest spot | Dashboard.tsx:79, 111, 122, 198; publish.py:576-577, 676; levels.gamma_profile levels.py:96-121 |
| B | Chart marker "flip" (only if > 0.25 from A), scrub readout, timeline | cap.flip | **Cumulative-strike flip**: cumulative sum of ITM per-strike 0DTE GEX from low to high strike, interpolated crossing nearest spot within ±5 % | Dashboard.tsx:80, 112; livepush.py:229-238, 270-274 (flip_src "0dte_cumulative") |
| C | Gamma Ladder "Flip" divider; Gamma Map levels.flip | repricedFlip ?? cumulative | **Strike-GEX re-priced flip**: each strike's ITM GEX ÷ BS-gamma at current spot gives an implied position; re-sum at spots S(1+i·0.0005), i∈[−100,100], with one ATM IV, T ≥ 15 min | GammaLadder.tsx:86; maptools.ts:135-153; gmap.ts:149-151 |

They differ because A re-prices contract-level OI with each contract's IV, C re-prices strike-level vendor GEX with one ATM IV, and B never re-prices (it assumes the strike profile is fixed as spot moves). On one-sided days B can have no crossing at all.

In the 21:15:16 capture (spot 722.45): B = **null** (no cumulative crossing; the profile stays negative). My recomputation of C (one ATM IV, T to 12/9 16:00) gives 723.3-728.3 depending on IV 0.10-0.30. My recomputation of A from the 12/8 15:59:47 ITM chain (12/9 expiry) gives **728.18**. The spec's **Flip 728.37** is therefore a re-priced flip (A or C), not the cumulative cap.flip.

**Recommendation for the app**: show one Flip = the Gamma Ladder / Gamma Map flip (C, fallback cumulative), labelled **"Flip"**, since the iOS Gamma Map mirrors that ladder. If the hero card keeps state.zero_gamma, label it **"Zero γ (chain)"**. Label cap.flip, if shown at all, **"Cumulative flip"**, and show "none" when null instead of hiding it silently. Longer term, pick one re-priced definition server-side and publish it as the single flip (needs Skeleton's yes).

## 5. Snapshot for DesignBot

Path: **/workspace/shared/neutro-ios/phase2-design/snapshot/SPY_2026-12-08_211516ET_tick_response.json**

- **Timestamp: 2026-12-08 21:15:16.304 ET** (captured_at 1796782516304), spot **722.45**, next-session 0DTE expiry 2026-12-09, overnight.
- No stored capture exists at 21:25:16. The nearest stored ones are 21:25:06.305 (spot 722.13) and 21:26:06.905 (spot 721.385). The only stored captures with spot exactly 722.45 in the evening are 21:07:42 and 21:15:16. So "9:25:16 PM" in the spec is very likely 9:15:16 PM with the digits swapped.
- Source: VM oracle-a1:/workspace/gamma/data/overnight/2026-12-09/SPY.jsonl.gz (the box copy has only rh_bars for that target day).
- Shape: the GET /api/tick response {tick, cap, hist, src, server_ts, received_at}. cap was rebuilt with the real livepush.build_cap (overnight.py:488) after restoring z := strikes and gamma_scope := "0dte" (see latent issue in §1). Check: rebuilt history snapshots equal the VM's persisted dash_base ring snapshots wherever timestamps coincide.
- Contents: full chart rows (58 strikes, 694-751, ±4 %), net GEX **−199,235,488**, net DAG **−51,291,400**, levels: call wall 728 (+11.58 M), put wall 715 (−146.33 M), tl.cw 728 / tl.pw 715, cap.flip null; history snaps close (16:01:05, spot 723.86), h1 (20:15:46), m5 (21:09:48); no 5-min heat columns overnight (cols = []).
- tick envelope is reconstructed (ts = capture time; spots.SPY = Robinhood 24_5 bar 21:15-21:16 = 722.45; QQQ/IWM, vix, itm budget not stored for that moment).
- Quotes: not in the tick payload. "_quotes" holds the 12/9-expiry option chain from the last ITM chain recorded 12/8 **15:59:47 ET** (~5.4 h earlier; no overnight option quotes are recorded), plus underlying RH 24_5 bar and Tradier SPY prevClose/high/low.
- No secrets.

Spec-number comparison for this capture: spot 722.45 ✔; call wall 728 ✔ but +11.58 M (spec 11.25 M); king 715 ✔ but −146.33 M (spec −150.54 M); flip 728.37 ✘ for cap.flip (null), consistent with a re-priced flip (~728.2). The spec's −150.54 M at 715 appears in stored captures around 18:31-18:33 ET (spot ~722.04). So the spec screenshot mixes values, or its level numbers come from a different moment.

## 6. Put wall vs King (715)

In the 21:15:16 capture, **yes, the put wall is the same strike as King: 715**. King (largest |GEX| near spot, any window from ±1.2 % to ±5 %) = 715 at −146.33 M; put wall (most negative GEX within ±5 %, livepush.py:241-247) = 715; Floor (most negative below spot within ±3 %, maptools.ts:120-123) = 715. That is why the ladder tag reads "KF".

**Expected, not a bug.** King is the largest absolute node, regardless of sign. Put wall is the most negative node. When the dominant node is negative, as here (715 is ~12× the next-largest node), both pick it. They differ only when the largest |GEX| node is positive. DesignBot's question 12 (exclude King from put wall) would be a definition change: don't do it without Skeleton's decision; better to show the stacked "KF" tag as the web does (GammaLadder.tsx:91).

---

## Collective Performance Mode note
- **What improved**: found the real 722.45 capture (21:15:16 ET, VM overnight store), traced the day-change error to ITM's prior_close_spot (wrong on several days, contradicted by Robinhood bars and Tradier prevClose 721.14), and separated the three flip definitions with code citations.
- **Why it matters**: the app would otherwise copy a wrong prior close and show mismatched flips; the overnight-store z-drop would silently empty replayed overnight maps.
- **How to apply**: app uses Vercel routes now, with a read-only per-device token later; day change from our own prior-session bar; one "Flip" = ladder/Gamma Map re-priced flip; KF stacking is expected.

Profit-or-cost line: no spend; read-only copies from the VM (a few MB), no ITM/Tradier calls made.
