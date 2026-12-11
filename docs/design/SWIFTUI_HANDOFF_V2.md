# SWIFTUI_HANDOFF_V2: Neutro Gamma iOS, flagship tier (DES-2)

Source of truth for the cloud implementing agent. It supersedes SWIFTUI_HANDOFF.md for **visual system, header, More screens, states and labels**. Everything v1 specifies about data binding (Models.swift contract, prior-close rules, flip/EM binding, replay, level menu, R/R, decisions D1–D7) **still applies** unless a row below says "changed in v2".

- Prototype: `mockups-v2/index.html` (single file, reads `data.json`). Serve the folder and open `index.html?screen=…&state=…&sym=…&dt=xxxl`.
- View model built from the Phase 1 fixtures and the real capture by `mockups-v2/checks/build_v2.py`; label map in `mockups-v2/fieldmap.json` (also `10).
- Checks: `mockups-v2/checks/check-v2.js` → `mockups-v2/checks.json` (1529/1529 pass), screenshots `mockups-v2/screenshots/` at 440×956 pt @3x.
- Real data: SPY capture 2026-12-08 21:15:16 ET (spot 722.45, prior close 721.14 for 12/07, flag ok → +1.31 / +0.18%), real playbook 12/8. **Synthetic, always badged Demo:** QQQ/IWM live+gamma, demo trades, demo P&L. **EXAMPLE (v1 carry-over):** flip 728.37, EM ±$7.90.

## 1. Direction: "Obsidian & Gold"
Warm OLED black, three stacked surfaces, ivory type, one brushed-gold accent. Gold = brand, selection, primary action, the spot marker and neutral "premium" charts (equity curve, AUC bars, landing band). **Gold never encodes direction.** Up/down has a single language everywhere (gamma, P&L, price change): cyan-teal = positive, crimson = negative. Amber is reserved for session state and warnings. Numbers are always tabular.

## 2. Colour tokens (exact)
| Token | Hex | Use |
|---|---|---|
| canvas | #050507 | app background (web --bg) |
| l1 | #0B0C10 | cards, tiles, ladder, grouped lists, segmented track (web --panel-solid) |
| l2 | #111218 | inner tiles, pills, icon buttons, sheet rows (web --panel2) |
| l3 | #17181F | selected small segment, bar tracks, symbol chips (web --panel3) |
| hair / hair2 | white 7% / white 12% | 0.5 pt borders / pill & button borders |
| hairGold | rgba(233,207,122,.22) | premium card rim, More icon tiles, selected small segment |
| t1 / t2 / t3 / t4 | #F5F1E8 / #C9C3B5 / #8E8A80 / #6E6A62 | primary / secondary / tertiary / quaternary text (web --txt…--dim) |
| gold | #D4AF37 | brand core, toggles on (web --gold) |
| goldPale | #E9CF7A | wordmark, section captions, active dock item, spot dot (web --gold-pale) |
| goldDeep | #A88424 | gradient end (web --gold-deep) |
| goldBg | rgba(212,175,55,.10) | spot key pill fill, active dock fill 9% |
| goldInk | #1A1408 | text on brushed gold |
| brushed | linear 180°: #F0DC9A 0%, #E9CF7A 18%, #D4AF37 52%, #A88424 100% | selected SPY/QQQ/IWM segment, CTA, spot divider pill, monogram |
| gPos | #2DD4BF | positive text, sparkline up, positive bars end |
| gPosBar | #0EA5E9 | positive bar gradient start (#0EA5E9 75% → #2DD4BF) |
| gNeg | #F43F5E | negative bars, King row tint (14% → 3%), error glyph |
| gNegText | #FB7185 | negative text, sparkline down |
| posNum / negNum | #9FE7DD / #F3B4BF | ladder figures |
| callWall | #38BDF8 | CALL WALL caption and key pill |
| flipAmber | #FBBF24 | flip divider text, EXAMPLE / WEAK PRIOR badge text |
| amber | #F59E0B | market pill (overnight / after hours / pre-market / closed), warnings |
| live | #10B981 | feed dot when fresh, market pill "Open" |

Web pos/neg (#2EE59D / #F25C69) are **not** used on iOS: one up/down language (decided, V2-D1). Web --warn #E0B25A is not used because it reads as gold next to the brand; amber #F59E0B replaces it.

```swift
enum NG2 {
  static let canvas = Color(hex: 0x050507), l1 = Color(hex: 0x0B0C10), l2 = Color(hex: 0x111218), l3 = Color(hex: 0x17181F)
  static let hair = Color.white.opacity(0.07), hair2 = Color.white.opacity(0.12), hairGold = Color(hex: 0xE9CF7A, opacity: 0.22)
  static let t1 = Color(hex: 0xF5F1E8), t2 = Color(hex: 0xC9C3B5), t3 = Color(hex: 0x8E8A80), t4 = Color(hex: 0x6E6A62)
  static let gold = Color(hex: 0xD4AF37), goldPale = Color(hex: 0xE9CF7A), goldDeep = Color(hex: 0xA88424), goldInk = Color(hex: 0x1A1408)
  static let brushed = LinearGradient(stops: [.init(color: Color(hex: 0xF0DC9A), location: 0), .init(color: Color(hex: 0xE9CF7A), location: 0.18),
                                              .init(color: Color(hex: 0xD4AF37), location: 0.52), .init(color: Color(hex: 0xA88424), location: 1)], startPoint: .top, endPoint: .bottom)
  static let gPos = Color(hex: 0x2DD4BF), gPosBar = Color(hex: 0x0EA5E9), gNeg = Color(hex: 0xF43F5E), gNegText = Color(hex: 0xFB7185)
  static let posNum = Color(hex: 0x9FE7DD), negNum = Color(hex: 0xF3B4BF), callWall = Color(hex: 0x38BDF8), flipAmber = Color(hex: 0xFBBF24)
  static let amber = Color(hex: 0xF59E0B), live = Color(hex: 0x10B981)
}
```

## 3. Type scale (pt at Large / default; all scale with Dynamic Type)
Every style is built with `.system(size:weight:design:)` wrapped in `@ScaledMetric` (or `Font.custom(…, relativeTo:)` equivalents) so it tracks the user's size. Digits: `.monospacedDigit()` on every number; ladder strikes and figures use `.monospaced` design.

| Role | Size / weight / tracking | relativeTo | Where |
|---|---|---|---|
| hero | 56 / semibold / −0.03 em, tabular | .largeTitle | Live price |
| largeTitle | 32 / bold / −0.02 em | .largeTitle | More list and More detail titles |
| display | 40 / semibold, tabular | .largeTitle | More hero numbers (Shadows, P&L) |
| title | 26 / semibold, tabular | .title | key-level tile values |
| title2 | 22–24 / bold, tabular | .title2 | card big numbers, stats tiles, sheet title |
| headline | 17 / semibold | .headline | symbol, regime title, trio values |
| body | 15 / regular–semibold | .body | list rows, contract lines |
| callout | 13.5 / regular | .callout | explanations, banners (13) |
| subhead | 12.5–13 / regular | .subheadline | row subtitles, kicker |
| footnote | 12 / regular | .footnote | stamps, notes, hi/lo |
| caption | 11 / semibold / +0.14 em UPPERCASE, goldPale 90% | .caption | section captions (web panel h3) |
| caption2 | 9.5 / bold / +0.10 em UPPERCASE, t3 | .caption2 | key-pill labels, ladder column heads |
| wordmark | 14 / bold / +0.22 em, goldPale | .subheadline | NEUTRO |
| ladder strike | SF Mono 15 / semibold | .body | Gamma ladder |
| ladder value | SF Mono 13.5 / bold; DAG 12 / medium t3 | .footnote | Gamma ladder |
| dock label | 10.5 / semibold, **fixed** | n/a | tab bar (system large-content viewer instead of scaling) |

**Dynamic Type rules.** Supported range: xSmall to xxxLarge (largest non-accessibility size, ≈1.353× Large; checked). At ≥ xxLarge (≈1.2×): two-column tile grids, trios, 4-up stat rows and the A/B "versus" pair stack to one column (the 4-up row becomes 2×2); the ladder hides the secondary column (DAG, shown in the row sheet); row values move under the label. No text truncates: numbers never wrap mid-token and are never ellipsised (checked). Accessibility sizes (AX1+) follow the same stacking rules plus a scroll view for the header row; not checked in this round.

## 4. Depth and materials
- Layering: canvas → l1 card (radius 22, 0.5 pt hair) → l2 inner tile (radius 12–16) → l3 track/chip. No drop shadows on cards; depth comes from tone steps.
- Premium card (price hero, More heroes, thesis, ring): l1 with a top-to-bottom tint #101116 → #0B0C10 and a 1 pt gold rim highlight across the top edge (gradient transparent → goldPale 55% → transparent, inset 18 pt from each side).
- Key-level tiles: gamma-tinted top glow, 7% of the tone fading to l1 at 70%, plus a 0.5 pt inner stroke at 35% (Call wall sky, King crimson).
- Glass dock: floating capsule 12 pt from the screen edges, 22 pt above the home indicator, height 70, radius 32; `.ultraThinMaterial` forced dark with an rgba(17,18,24,.66) tint, 24 pt blur, saturation 1.4, a 0.5 pt white 9% stroke, an inner top highlight of white 8%, and a shadow of black 60% (radius 40, y 18).
- Header and segmented bar sit on canvas (no blur); content scrolls underneath them.
- Sheets: #0E0F14, top radius 30, grabber 38×5 #3A3B44, scrim black 55%.
- Spot divider: 1.5 pt gold gradient line (goldDeep → goldPale → goldDeep) with a 12 pt gold glow at 55%; pill uses the brushed gradient.

## 5. Motion
| Interaction | Spec |
|---|---|
| Segment / tab selection | `.spring(response: 0.32, dampingFraction: 0.86)`, matchedGeometryEffect on the brushed capsule |
| Sheet present / dismiss | `.spring(response: 0.42, dampingFraction: 0.82)` (CSS cubic-bezier(.2,.9,.25,1.05) 420 ms) |
| Toggle thumb | `.spring(response: 0.30, dampingFraction: 0.75)` |
| Price / numbers update | `.contentTransition(.numericText(value:))`, 0.25 s easeOut; no colour flash |
| Skeleton shimmer | 1.4 s linear loop, gradient #0F1015 → #1A1B22 → #0F1015; reduce-motion → static l1 |
| Skeleton → content | crossfade 0.22 s plus 6 pt rise |
| Toast | 0.25 s ease in, holds 1.4 s |
| Feed "connecting" dot | opacity pulse 0.35 ↔ 1, 1.2 s |
| Bars on data change | width/height spring `response 0.45, damping 0.9`; no animation on first paint |

Reduce Motion: replace springs with 0.2 s opacity fades; no shimmer, no pulse.

## 6. Data-viz styling
- **Ladder bars** (Gamma Map): diverging from a centre hairline axis; positive bars grow right with gradient gPosBar 75% → gPos, negative bars grow left with gNeg 60% → gNeg; height 10, radius 3. **Scale: square-root of |value| / max|value| (changed in v2)**: on linear scale the −$146M King flattens every other strike to a hairline (see the v1 Settings linear/sqrt control; sqrt is now the default and the only mode shown).
- **Gamma profile** (Live): vertical bars by strike over ±2.2% of spot, the same colours and sqrt scale, a zero line of white 12%, and a vertical gold spot line with a 4 pt gold dot on the axis. Captions under the bars: "King 715" (gNegText) and "Call wall 728" (callWall), 11 pt semibold.
- **Sparkline** (hero): 1.8 pt line, teal when spot ≥ prior close, else coral; area fill of the same tone from 22% to 0; dashed prior-close line in t4 (3/4); gold end dot (r 3.2 with a 7 pt glow at 25%). Prior-close rules are unchanged from v1 `3.
- **Probability bars** (Belief regimes, landing buckets, Learning replay): track l3, 6 pt high; fill t2 at 45%; the top item gets the brushed fill and t1 label.
- **Equity curve** (P&L): 2 pt goldPale line, gold area from 28% to 0 (neutral; the hero number carries direction).
- **AUC bars** (Research): gold gradient bars on a dashed 0.50 baseline.
- **Daily bars** (UOA): teal or crimson by sign on a dashed zero line.
- **Landing rail** (Belief): 60-min range band at t2 10%, 30-min band at t2 20%, 80% landing band in gold 28% with a goldPale rim, median tick goldPale, and the median label in mono above it.
- **Split bar** (Review): pass teal, fail crimson, void #3A3B44, 2 pt gaps.

## 7. Chrome
### 7.1 Header (fits 440 pt at every size up to xxxLarge; checked)
One row, 16 pt leading and 12 pt trailing insets, height 36 + 8×scale:
`[NEUTRO wordmark] ⟷ spacer ⟷ [market pill] [feed pill] [mute] [settings]`
- **Market pill (exactly one):** from `MarketCalendar.sessionOf` plus `tick.overnight.on`: "Open" (live tone), "Pre-market", "After hours" (16:15–20:00 ET), "Overnight" (tick.overnight.on), "Closed" (weekend/holiday). All non-open states use amber (fill 10%, border 38%, text #FBBF24, 7 pt dot). **It replaces v1's duplicate AFTER HOURS / OFF chips.** The 0DTE phase pill (D1) lives in the Gamma Map tools row, not in the header.
- **Feed pill:** dot + source label + age. Fresh: green dot with a 3 pt halo, label "24/5 feed" (spot src rh-24_5) or "ITM feed", age "4s" from tick age. Stale (> 30 s; overnight 90 s): amber dot and amber age. Offline / error: crimson dot, "Offline". Loading: grey pulsing dot, "Connecting". Demo: gold dot, "Demo data". Accessibility label: "Feed: <label>, updated <age> ago".
- **Mute / settings:** 36 pt circular l2 buttons (44 pt hit area). Muted → speaker-slash icon in goldPale with a gold rim, and the toast "Alerts muted".
- **Fitting (`ViewThatFits`, in this order):** tier 0 is the full layout. Tier 1 swaps the wordmark for a 30 pt brushed-gold "N" monogram and drops the feed label (dot + age). Tier 2 also drops the age (dot only). The prototype measures exactly this: tier 0 at default size, tier 1 at xxxLarge (screenshots 02, 32).
- Removed from the header: the ITM chip and the OFF chip (the feed pill covers the source; the ITM / 24-5 source shows as its label).

### 7.2 Symbol picker
Full-width segmented control under the header (l1 track, radius 12, 3 pt padding). Selected segment = brushed gold with goldInk text plus an inner top highlight. Each segment has a 6 pt regime dot (crimson for net gamma < 0, teal otherwise). Shown on Live, Gamma, Signals, Trades and on the per-symbol More pages (Belief, Context); hidden on the More list and the global More pages.

### 7.3 Dock
Five items: Live Map, Gamma Map, Signals, Trades, More. Icons 22 pt; label 10.5 semibold. The active item gets goldPale plus a 9% gold capsule behind it. Labels are fixed size (system large-content viewer on long-press at AX sizes).

## 8. Screens
### 8.1 Live Map
Order: [Demo banner if demo] → session banner → price hero → regime card → Key levels (2×2) → Gamma profile → Open positions.
- **Session banner** (amber card, moon glyph): "**Overnight** · levels for the Wed 12/9 0DTE. Options are closed; spot is from the 24/5 feed." After hours: "**After hours** · 4:15–8:00 PM ET. Levels are from the close; the next 0DTE map starts at 9:30 AM ET." Hidden in RTH.
- **Hero:** symbol + full ETF name; stamp "Tue 12/8 · 9:15 PM ET" over the source "Robinhood 24/5"; price; change line "+1.31 (+0.18%)" in teal/coral, then "vs 12/7 close · 721.14" in t3 (v1 prior-close chip and mismatch rules unchanged); sparkline; "Session low 719.36" and "Session high 725.82".
- **Regime card:** 3 pt crimson or teal side bar. Title "Negative gamma" plus "−$199.2M net"; one-line meaning (short gamma: "Dealers are short gamma: they sell into drops and buy into rips, so moves stretch." / long gamma: "Dealers are long gamma: they lean against moves, so price tends to pin."); sub-line "Delta-adjusted gamma −$51.3M · 0DTE only".
- **Key levels:** Call wall 728 (+$11.6M · +5.55 from spot), King · Put wall 715 with a crown (−$146.3M · −7.45 from spot; merged label when the strikes are equal), Gamma flip 728.37 (EXAMPLE badge + "+5.92 from spot · 0DTE re-priced"; "—" and "No flip in range" when null), Expected move ±$7.90 (EXAMPLE + "714.55–730.35 · ATM straddle"; "—" and "Hidden until a fresh straddle" when hidden by the v1 D4 rule).
- **Open positions:** the row "No open SPY, QQQ or IWM positions" when flat; otherwise rows styled like Trades / Open.

### 8.2 Gamma Map
Controls: small segmented "Net gamma | Delta-adjusted" (switches the bar metric, and the secondary column shows the other metric). **Sticky key-pill strip:** Spot (gold), King, Call wall, Flip. Ladder card: columns Strike · bar · Gamma · Delta-adj. Rows are 34 + 10×scale tall. The King row gets the crimson tint and the caption "KING · PUT WALL"; the Call-wall row gets a callWall caption "CALL WALL". The spot divider "▶ 722.45" sits between the strikes around spot (brushed pill on a glowing gold line). The flip divider is a dashed amber line with the pill "Flip 728.37 · example". On open, the view auto-scrolls so spot sits mid-screen. Footer: "0DTE gamma, Wed 12/9 expiry · captured 9:15 PM ET. Long-press King or Call wall to copy or open risk/reward." v1 behaviours (touch column in RTH, replay, level menu, EM rail, phase pill) keep their v1 specs and pick up v2 tokens.

### 8.3 Signals (filtered by the selected symbol)
Banner while the watcher is off: "**Watcher is off** · it runs 9:45 AM–3:30 PM ET. Showing the Tue 12/8 session." Signal card: symbol chip, setup label ("Range fade", "Negative-gamma squeeze", "King node"), time; badges ↑ Long / ↓ Short, "Paper · not posted", regime. A trio of Entry / Target (teal) / Stop (coral). Alignment meter: teal fill to the alignment, a goldPale tick at the requirement, "Alignment 67% · needs 62%" and "Reward : risk 0.96R". Contract line "720 call · Tue 12/8 · 1 contract · IV 19% · EM ±$6.31". Reason text = the `why` segments with engine tokens removed (rule: split on ";", drop segments containing setup score, snake_case tokens or rvolN; map "neg gamma" to "negative gamma", "zdte" to "0DTE", "KN" to "the King node"; use a real minus and "→"; questions.md 3). Watch feed: time column plus "**SPY · King node building**" and its cleaned text. Empty for the symbol: "No SPY signals in the Tue 12/8 session" / "No watch notes for SPY in this session." Footer: "Paper and log-only. Nothing is executed."

### 8.4 Trades (index universe only)
Open | Closed small segmented control. **Filter: symbol ∈ {SPY, QQQ, IWM}; multi-leg modelled brief rows are excluded** (they are counted on P&L). With nothing left: the empty state (gold-rim glyph) "No SPY, QQQ or IWM trades yet" / "Trades from Neutro's published book show up here with live marks. Other tickers are filtered out." Footer on every Trades view: "Read-only. Marks come from Neutro's published book; nothing here places an order." (replaces v1's "…not a new order"). Open card: symbol chip, contract "723 call · Wed 12/9", unrealised P&L "+$64.00 +26.6%" (1 contract), "Mark 3.05 · 12s ago / Entry 2.41 · peak +31.1%", a stop→target rail with a gold marker at the underlying, "Stop 720.80" and "Target 726.00". Closed row: chip, contract, "Mon 12/7 · 10:12 AM–10:41 AM ET · 1.88 → 2.64 · Target hit", P&L. Summary strip: Net · Wins · Size 1 ct · Data.

### 8.5 More list
Large title "More" and the kicker "Performance, model and research. Everything here is read-only." Three grouped lists: **Performance** (P&L, Shadows, Unusual options), **Model** (Belief, Review, Learning), **Research** (Research, Strategy book, Context). Each row has a 36 pt gold-rim icon tile, a title, a one-line live summary (e.g. "Live exit rule +$1,428.50 · 16 trades", "Scanner off · ask-to-bid −$16,343.02", "SPY Range · 39.8% odds", "Wed 12/2 · 28 of 86 passed") and a chevron.

### 8.6 More detail pages (shared frame)
"‹ More" back (goldPale), large title, kicker, then a stamp row: a "Read-only" badge plus the publish stamp ("Published Thu 11/19 · 8:23 PM ET"), from the payload's own time fields (published_at / generated_at / built / t_ms), always in ET.
| Page | Composition (top to bottom) | Store keys |
|---|---|---|
| **P&L** | Real: empty state "No graded SPY, QQQ or IWM trades yet" / "1 modelled SPY brief trade is counted but kept out of the stats…" plus the footnote "one contract per trade, held to its exit. No partial exits." Demo: hero net (1 contract) + gold equity curve; Quality tiles (Profit factor, Per trade, Max drawdown, Win rate); By symbol rows. | meta, trades_closed |
| **Shadows** | Hero "Live exit rule · all trades" net + "16 trades · 37.5% win rate · avg win $371 / loss −$80"; Exit shadows cards (name, Shadow/Live badge, Δ vs live rule big, description, Shadow net · Win rate · Trades, Review date); Entry shadows cards (real-quote net, Real-quote trades · Win rate · Model net); By setup rows; paper-only note (swap stays web-only). | shadows |
| **Unusual options** | Status strip Scanner · Armed · Confirmed · Open; "As run" versus card: At mid (optimistic) vs Buy ask, sell bid (gold-rimmed = the honest one) + note; Exit profile cards (ask-to-bid net big; At mid · Mid-limit fills · Missed winners); By symbol (index only); Daily net at mid bars; shadow-only note. | uoa |
| **Belief** (per symbol) | Thesis card: Most likely regime (big) + Confirmed / Not confirmed yet badge, stance · volatility · spot, Target and Confidence tiles, "Thesis breaks if" rows (Price above 730.61 · Range high broke …); Regime odds bars; Landing zone rail + legend (Most likely close, 80% landing band, Likely range next 30 min / 60 min) + top buckets; Level defense rows (strike · side · label · score · gamma); Services rows (Quote feed, Reasoner, Flow budget). | belief, landing_zones, defense, t226_status |
| **Review** | What happened (3 symbol tiles: day type, range, close); Hypotheses graded "28 of 86 passed" + split bar; Game plan tiles + WEAK PRIOR badge + note; Self-review history tiles (Landing band coverage, Direction hit rate, Brier score, Review cost). | hypotheses (review, gameplan, review_hist) |
| **Learning** | Ring: Idea hit rate 30.5% (18 wins of 59 graded · 14 targets, 35 stops); By source; By symbol (index only, or "No index ideas graded"); Replay bars "right direction after 30 min" + replay note; Latest brief card (heading, first paragraph, Updated stamp; box paths stripped). | journal, docs |
| **Research** | Status strip Sessions · From · To · Version; Move-model AUC bars by month + Brier-skill note; Early-warning card (Drift toward flip, +1.7 pts, 95% range, Not significant badge); Strongest forward links (rebuilt from leadlag_forward, never the raw findings strings); Live scores (Chance of a big 30-min move per symbol). | research |
| **Strategy book** | Status strip Mode · Forward days · Ready · Sealed; Regimes rows (label · variants and status counts · state); Ready for review (empty: "No variant has beaten the live sniper here yet."); Open question card; Recent changes (Variant 1B23AC · Forward testing → Retired); Execution readiness (Real-quote fills (OPRA) · Not ready). | strategy_book |
| **Context** (per symbol) | Mapped liquidity zones (rank tile, ETF range, "Day-top zone · centre 728.50 · persistent", size $1.16B) + context-only note; Implied move tiles (ATM implied vol, Session move, Move to close, Expiry type Same day / Next day); Closing map (spot, net gamma, King + its gamma, Call wall, Put wall, Gamma flip); Tape activity tiles (Off-exchange share 39.0% · −0.92 sd below 20-day norm; Average trade size; VWAP). Missing per symbol → the inline empty row ("No mapped levels yet for IWM." / "Not published for IWM."). | ctx |

## 9. States (every main screen, and every More page; all checked)
| State | Trigger | Treatment and exact copy |
|---|---|---|
| Loading | first fetch / retry | Skeleton blocks shaped like the screen (hero 250, regime 96, 4 tiles; ladder: 12 rows 38 pt, fading), shimmer per `5. Header feed pill: "Connecting". Resolves to content by crossfade. |
| Timeout | no response in **10 s** (V2-D3) | The skeleton shows "Still connecting… N s" and then switches to the error card: "Neutro is taking too long" / "No response after 10 seconds. Your connection may be slow, or the server may be busy." / mono "Timed out after 10 s" / brushed CTA "↻ Try again" (back to Loading). |
| Error | HTTP error / offline with no cache | Error card (crimson glyph): "Can't reach Neutro" / "The last request failed. Old numbers are hidden so nothing stale passes for live." / "HTTP 502 · tick request" / "Try again". Feed pill "Offline". With a cache < 15 min: keep content, dimmed 60%, plus a banner "Showing 9:15 PM ET data · reconnecting" (spec only; not drawn in the prototype). |
| Demo | Settings → Demo data, or a symbol without a real capture | Dashed-gold banner "**Demo data** · SPY, QQQ and IWM only. Turn it off in Settings." (or "…This capture has real data for SPY only."), a "Demo" badge on the hero / each demo card, feed pill "Demo data". Only SPY, QQQ, IWM may appear (checked). |
| Overnight / after hours | tick.overnight.on / sessionOf = AH | Amber market pill + session banner (`8.1); Signals "Watcher is off" banner. |
| Empty | key null / no capture | Live: "No capture yet for SPY" / "The first capture of the session lands at 9:30 AM ET. Levels appear here the moment it does." · Gamma: "Waiting for the 0DTE map" / "Neutro needs one live capture for SPY to draw the ladder." · Signals: "No signals yet today" / "The watcher runs 9:45 AM–3:30 PM ET. New setups appear here and ping your phone." · Trades: `8.4 empty · More pages: "Nothing published yet" / "This page fills in after the nightly job runs, shortly after the close." |

Prototype URLs: `?state=loading|timeout|error|empty|demo|overnight|afterhours`; add `&fast=1` for the 1.5 s compressed timeout used by the harness (the real value is 10 s).

## 10. Field → label map
Rule: **no raw key or engine token reaches the screen.** Every field below is shown with that label and format, or is dropped for the reason given. Engine vocabulary maps through one dictionary (build_v2.py `LBL`): range→Range, trend_up→Trend up, vol_expanding→Expanding, range_fade→Range fade, neg_squeeze→Negative-gamma squeeze, king_node→King node, cw_roll_down→Call wall rolls down, live_watch→Live watcher, day_top→Day-top zone, pos_pin→Positive-gamma pin, neg_trend→Negative-gamma trend, forward-testing→Forward testing, killed→Retired, no-edge-yet→No edge yet, contested→Contested, drift_to_flip→Drift toward flip, stop→Stopped, target→Target hit. Unknown keys fall back to "Sentence case with spaces" and are logged; a fallback must never ship (the harness fails on any snake_case on screen). Money: "+$1,428.50" / "−$16,343.02" (real minus U+2212); gamma "−$199.2M" / "+$11.6M" / "$1.16B"; percent one decimal; dates "Wed 12/9"; times "9:15 PM ET".

The screenshot-reported offenders, fixed:
| Raw (v1 build) | v2 |
|---|---|
| off_exch_pct −0.26 | Context › Tape activity: "Off-exchange share 39.7%" + "−0.26 sd below 20-day norm" (the −0.26 was z_off_exch_pct) |
| fut | dropped (futures mapping, questions.md 2) |
| king / king_gex | Context › Closing map: "King 730" + "−$18.3M" |
| is_0dte | Context › Implied move: "Expiry type: Same day / Next day" |
| zones | Context › "Mapped liquidity zones" card |
| "8 fields" chips | removed; no generic field dumps anywhere |
| date wrapped one char per line | dates are single tokens ("Fri 12/4"), never wrapped (checked: no single-token wrap) |
| regime_top / regime_top_confirmed / regime_top_raw | Belief: "Most likely regime" / "Confirmed · Not confirmed yet" badge / dropped |
| remaining_range_im | Belief: "Range left today (× implied move)", hidden while null |
| range_60m 644.49–656.87 (and 646.31 / 655.05 = range_30m) | Belief › Landing zone: "Likely range, next 60 min 644.49–656.87" / "next 30 min 646.31–655.05" (QQQ) |
| NVDA / AMD / MSFT trades, multi-leg SPY brief | filtered out of Trades (index universe; brief rows counted on P&L only) |
| Header AFTER HOURS ×2, OFF, ITM | one market pill + one feed pill (`7.1) |

Full table (generated from fieldmap.json):
| Screen | Source field(s) | Label in the app | Format / example | Status |
|---|---|---|---|---|
| Live Map | `tick.spots.SPY.p` | Price | 722.45 (2 dp, tabular) | shown |
| Live Map | `tick.prior_close.SPY.prior_close` | vs 12/7 close | +1.31 (+0.18%) | shown |
| Live Map | `cap.net_gex` | Net gamma (0DTE) | −$199.2M | shown |
| Live Map | `cap.net_da` | Delta-adjusted gamma | −$51.3M | shown |
| Live Map | `cap.levels.0dte.call_wall` | Call wall | 728 · +$11.6M | shown |
| Live Map | `cap.levels.0dte.put_wall / King` | King · Put wall | 715 · −$146.3M | shown |
| Live Map | `gmap.levels.flip (+flip_src)` | Gamma flip | 728.37 + source tag | shown |
| Live Map | `gmap.straddle` | Expected move | ±$7.90 (hidden when stale > 15 min) | shown |
| Live Map | `cap.session / tick.overnight.on` | Market pill | Overnight / After hours / Pre-market / Open / Closed | shown |
| Live Map | `tick.spots.SYM.src` | Feed pill source | rh-24_5 → 24/5 feed; itm → ITM feed | shown |
| Live Map | `cap.target_session` | Next 0DTE session | Wed 12/9 | shown |
| Live Map | `cap.z_n, cap.n, cap.gamma_scope, cap.note` | — | — | dropped: engine internals |
| Signals | `playbook.live.signals[].type` | Setup | — | shown |
| Signals | `playbook.live.signals[].dir` | Direction | — | shown |
| Signals | `playbook.live.signals[].entry / target / stop` | Entry · Target · Stop | — | shown |
| Signals | `playbook.live.signals[].rr` | Reward : risk | — | shown |
| Signals | `playbook.live.signals[].alignment / align_need` | Alignment (needs N%) | — | shown |
| Signals | `playbook.live.signals[].align_parts.*` | Regime · Levels · 0DTE map · Open interest · Flow · Volume | — | shown |
| Signals | `playbook.live.signals[].option.strike/right/expiry` | Contract | — | shown |
| Signals | `playbook.live.signals[].why` | Reason (segments with engine tokens removed) | — | shown |
| Signals | `playbook.live.signals[].atm_iv` | ATM IV | — | shown |
| Signals | `playbook.live.signals[].em` | Expected move | — | shown |
| Signals | `playbook.live.signals[].status / posted` | Paper · not posted | — | shown |
| Signals | `split_tape, exit_rule, regime_shift, state_x, iv_policy, grace_min, cat_stop, time_stop_min, multi_leg_ok, allow_short_premium, bias_changes, src` | — | — | dropped: engine internals; exit rule is summarised in the contract sheet copy |
| Trades | `trades_open.open[] (symbol ∈ SPY/QQQ/IWM)` | Open position | strike + right + expiry · 1 contract | shown |
| Trades | `entry_mid / mark_mid` | Entry · Mark | 2 dp | shown |
| Trades | `upnl_mid / ret_mid` | P&L · Return | +$64.00 · +26.6% | shown |
| Trades | `target / stop / peak_ret` | Target · Stop · Peak | 2 dp · % | shown |
| Trades | `mark_age_s` | Mark age | 12s; > 30 s amber, > 120 s crimson | shown |
| Trades | `trades_closed.closed[].reason` | Exit reason | Target hit / Stopped / Time exit | shown |
| Trades | `shadow_k67_floor, shadow_k75_floor, shadow_t25be_floor, shadow_t15p3_floor, ratchet_*, prem_stop_px, half_taken, cat, mode` | — | — | dropped: shadow/engine internals; see Shadows |
| Trades | `non-index symbols (NVDA, AMD, MSFT) and multi-leg brief rows` | — | — | dropped: out of the SPY/QQQ/IWM universe; brief rows are modelled |
| Shadows | `live_baseline.all.net` | Live exit rule, net | +$1,428.50 | shown |
| Shadows | `live_baseline.all.n / win_rate / avg_win / avg_loss` | trades · win rate · avg win / loss | 16 · 37.5% · $371 / −$80 | shown |
| Shadows | `exits[].name / desc` | Card title / description | text | shown |
| Shadows | `exits[].all.delta` | vs live rule | +$264.48 | shown |
| Shadows | `exits[].all.shadow.net / win_rate / n` | Shadow net · Win rate · Trades | — | shown |
| Shadows | `exits[].review` | Review date | Mon 11/24 | shown |
| Shadows | `entries[].all.real.net / n / win_rate` | on real quotes · Real-quote trades · Win rate | — | shown |
| Shadows | `entries[].all.model.net` | Model net | — | shown |
| Shadows | `strategies.all.by_setup[]` | By setup row | setup label · n · win % · net | shown |
| Shadows | `stale_skip, filters, entries_error (shown as banner when set), exit_profiles.swap_history, trades[]` | — | — | dropped: not needed on phone / banner only |
| UOA | `status.enabled / armed_n / confirmed_n / open_n` | Scanner · Armed · Confirmed · Open | On/Off · counts | shown |
| UOA | `as_run.mid.net / win_rate` | At mid (optimistic) | +$8,549.48 · 51.2% | shown |
| UOA | `as_run.cons.net / win_rate` | Buy ask, sell bid | −$16,343.02 · 24.8% | shown |
| UOA | `profiles[].cons.net / n` | ask-to-bid net, trades | — | shown |
| UOA | `profiles[].mid.net` | At mid | — | shown |
| UOA | `profiles[].mid_limit.fill_rate` | Mid-limit fills | 5.8% | shown |
| UOA | `profiles[].mid_limit.missed_winners_usd` | Missed winners | $10,225 | shown |
| UOA | `by_symbol[] (index only)` | By symbol row | symbol · n · win % · net ask-to-bid | shown |
| UOA | `by_day[].mid.net` | Daily net at mid (bar chart) | — | shown |
| UOA | `open[], trades[] rows with non-index symbols, today_stats (all zero)` | — | — | dropped: index universe; empty today |
| P&L | `metrics.cats.*.mid_1c.net` | Net P&L (1 contract) | — | shown |
| P&L | `n` | Trades | — | shown |
| P&L | `win_rate` | Win rate | — | shown |
| P&L | `profit_factor` | Profit factor | — | shown |
| P&L | `expectancy` | Per trade | — | shown |
| P&L | `max_dd` | Max drawdown | — | shown |
| P&L | `metrics.cats.*.mid / cons (split-position)` | — | — | dropped: 1-contract rule: only *_1c fields are shown |
| Learning | `journal.overall[0].hit_rate / wins / graded / targets / stops` | Idea hit rate | 30.5% ring | shown |
| Learning | `score_by_source[].key / hit_rate / graded` | By source row | Live watcher 67% · 3 graded | shown |
| Learning | `score_by_symbol[] (index only)` | By symbol row | — | shown |
| Learning | `replay_score_by_type[].dir_ok_30m` | Right direction after 30 min | bar + % | shown |
| Learning | `replay_note` | Replay footnote | text | shown |
| Learning | `docs.brief.md` | Latest brief | native markdown; file names and box paths stripped | shown |
| Learning | `docs.brief.mtime` | Updated | Thu 11/19 · 8:46 AM ET | shown |
| Learning | `journal.ideas[] non-index symbols, avg_pnl (option $ per share)` | — | — | dropped: index universe; avg_pnl_pct used instead where shown |
| Research | `n_days / days[0..1] / version` | Sessions · From · To · Version | 71 · Wed 8/5 · Fri 11/20 · T176 | shown |
| Research | `model.folds[].auc / test_month` | Out-of-sample AUC by month | bar per month, 0.50 baseline | shown |
| Research | `model.folds[].bss` | Brier skill vs climatology | +9.9% | shown |
| Research | `early_warning[].type / excess_sd15 / excess_sd15_ci / n / ndays / base_sameday15` | Early warning card | Drift toward flip · +1.7 pts · 95% range −2.4 to +6.6 | shown |
| Research | `leadlag_forward[].feat / h / y / r / p / fdr10 / sym / measure` | Forward link row | Net-gamma change → 15-min return · r +0.025 · p 0.01 | shown |
| Research | `live_today.rows[].p_move30 / et / spot` | Chance of a big 30-min move | 7.0% | shown |
| Research | `X, x_ratio, X_alt, qqq_threshold_compare, raw_vs_da, leadlag_curves, by_bucket, library, coverage, findings[] (raw strings)` | — | — | dropped: research internals; findings strings carry engine tokens, so they are rebuilt from leadlag_forward |
| Belief | `belief.syms.SYM.regime_top` | Most likely regime | — | shown |
| Belief | `regime_top_confirmed` | Confirmed / Not confirmed yet | — | shown |
| Belief | `regime.{pin,range,trend,squeeze,waterfall}` | Regime odds bars | — | shown |
| Belief | `vol` | Volatility: Expanding / Normal / Contracting | — | shown |
| Belief | `thesis.stance / target / conf` | Stance · Target · Confidence | — | shown |
| Belief | `thesis.kill[].kind / level / value / why` | Thesis breaks if… | — | shown |
| Belief | `landing_zones.SYM.landing.median` | Most likely close (median) | — | shown |
| Belief | `landing.p10_p90` | 80% landing band | — | shown |
| Belief | `landing.top[]` | Top landing buckets | — | shown |
| Belief | `range_30m` | Likely range, next 30 min | — | shown |
| Belief | `range_60m` | Likely range, next 60 min | — | shown |
| Belief | `defense.SYM.ladder[].k / side / label / score / gex` | Level defense row | — | shown |
| Belief | `defense.flow.n_events` | Flow events, last 15 min | — | shown |
| Belief | `t226_status.tradier` | Quote feed | — | shown |
| Belief | `t226_status.llm` | Reasoner | — | shown |
| Belief | `t226_status.flow_budget` | Flow budget | — | shown |
| Belief | `remaining_range_im` | Range left today (× implied move) | e.g. 0.6×; row hidden while null | shown |
| Belief | `regime_top_raw, regime_shift, regime_forecast, trend_confirmed, trend_flags, calib, touch{} (all 0.0), c{} defense components` | — | — | dropped: null / diagnostic only |
| Review | `review.happened.SYM.label / move / close` | What happened: day type · range · close | Mixed · ±1.88 · 739.79 | shown |
| Review | `review.hypotheses.n / pass / fail` | Hypotheses graded (pass / fail / void) | split bar | shown |
| Review | `gameplan.templates.SYM` | Game plan template | Positive-gamma pin | shown |
| Review | `gameplan.note` | Weak prior footnote | rewritten copy | shown |
| Review | `review_hist.landing.all.coverage_p10_p90 / dir_hit / dir_calls / brier / brier_base` | Landing band coverage · Direction hit rate · Brier score | — | shown |
| Review | `review_hist.llm.usd_booked / reviews` | Review cost | $0.24 | shown |
| Review | `gameplan.discord_post, feed_to_entry, landing_hit{}, anchor_hurt{}, gameplan_invalidated, event` | — | — | dropped: flags shown only as the Weak prior badge / banner |
| Book | `shadow / forward_sessions / ready_for_review / seal.days` | Mode · Forward days · Ready · Sealed | — | shown |
| Book | `regimes.KEY.state / variants / status_counts` | Regime row | Negative-gamma trend · 39 variants · No edge yet | shown |
| Book | `questions[0].question / regime / day` | Open question card | text | shown |
| Book | `audit[].vid / regime / from_status / to_status / ts_ms` | Recent change row | Forward testing → Retired | shown |
| Book | `execution.opra.entitlement / ready_to_promote` | Real-quote fills (OPRA) | Not ready · Entitlement unchecked | shown |
| Book | `schema, rules, grid, extension, calibration, audit_counts, seal.sha256, proposals, calib_run, taxonomy_run, graded[], changes[]` | — | — | dropped: build internals |
| Context | `ctx.zones.SYM.zones[].etf[0..2]` | Zone range (low–high, centre) | 728.08–728.91 | shown |
| Context | `zones[].rank / kind / notional / persistent` | Rank · Day-top zone · Size · Persistent badge | $1.16B | shown |
| Context | `zones.SYM.session` | Zone session date | Fri 12/4 | shown |
| Context | `implied.SYM.atm_iv` | ATM implied vol | 20.1% | shown |
| Context | `implied.move_session` | Session move | ±$3.98 | shown |
| Context | `implied.move_to_close` | Move to close | — when null | shown |
| Context | `implied.is_0dte` | Expiry type: Same day / Next day | — | shown |
| Context | `implied.expiry` | expiry date | Mon 12/7 | shown |
| Context | `closing.SYM.spot / net_gex` | Closing map header | 728.83 · −$72.2M | shown |
| Context | `closing.king / king_gex` | King + its gamma | 730 · −$18.3M | shown |
| Context | `closing.call_wall / put_wall / flip` | Call wall · Put wall · Gamma flip | — | shown |
| Context | `activity.SYM.off_exch_pct + z_off_exch_pct` | Off-exchange share + sd vs 20-day norm | 39.0% · −0.92 sd below | shown |
| Context | `activity.avg_size + z_avg_size` | Average trade size | 78 sh | shown |
| Context | `activity.vwap / n_hist` | VWAP · history days | — | shown |
| Context | `activity.date` | Tape date | Fri 12/4 | shown |
| Context | `zones.*.fut, fut_wide, etf_wide, ratio, ratio_how, contract, map_err_bps; implied.fut; closing.fut; ratios{}` | — | — | dropped: futures mapping: Skeleton trades the ETFs only (questions.md) |
| Context | `constituents{} (NVDA, MSFT, AAPL…)` | — | — | dropped: single stocks outside the index universe (questions.md) |
| Context | `schema, display_only, gex_refresh, notes.constituents, implied.lo/hi/as_of` | — | — | dropped: internals or null |

## 11. Checks (mockups-v2/checks/check-v2.js → checks.json)
Run: serve `mockups-v2/` on 127.0.0.1:8766, then `node checks/check-v2.js --shots`. **1529 / 1529 pass** over 266 audited renders. Matrix: 2 text sizes (default 1.0, xxxLarge 1.353) × {Live, Gamma, Signals, Trades} × {SPY, QQQ, IWM} × {overnight, after hours, demo, empty, error, loading}, plus the More list, all 9 More pages × {overnight, demo, empty, error} (Belief and Context × 3 symbols), demo Trades open/closed, and the Settings sheet. Every render is audited for:
1. **No raw snake_case** in visible text or accessibility labels (regex `\b[a-z][a-z0-9]*_[a-z0-9_]+\b`), no "N fields" chips, and none of the reported raw keys.
2. **No overflow or clipping at 440 pt**: every text run's line boxes sit inside their nearest visual container (card, tile, pill, row) and inside the 440 pt screen; no overflow-hidden element is clipping content.
3. **No single-token wrap** (a date or number broken across lines).
4. **Tickers only SPY / QQQ / IWM**: no NVDA, AMD, MSFT, AAPL, AMZN, GOOGL, META, AVGO, TSLA, NFLX, MES, MNQ, ES, NQ, RTY, M2K anywhere; every symbol chip ∈ {SPY, QQQ, IWM}.
5. **Header fits**: the row does not overflow; the market pill, feed pill, mute and settings are all visible inside it; exactly one market pill and one market-state word.
Plus: every state renders its marker (skeleton, resolves, error + retry, empty, demo badge, overnight banner, after-hours pill); the timeout flow (skeleton → "Timed out after 10 s" → Try again → skeleton → data); data truth (722.45; +1.31 (+0.18%) vs 12/7 close 721.14; call wall 728; King · Put wall 715; EXAMPLE tags; SPY not badged demo and QQQ badged); real Trades empty for all 3 symbols (open and closed); taps (More row → Belief, back, mute, settings, demo toggle → badged demo trade, gamma column switch); and no JS errors.

## 12. Decisions (v2)
| # | Decision | Why |
|---|---|---|
| V2-D1 | One up/down language: teal = positive, crimson = negative, for gamma, P&L and price change. The web green/red are not used. | Three colour pairs on one phone screen reads as noise; gamma is the product's core meaning, so it sets the pair. |
| V2-D2 | Spot marker is gold (changed from v1 sky). | Spot is "you are here", the brand moment on every map; it matches the web's gold spot glow. Sky stays only as the Call-wall caption and the positive bar gradient start. |
| V2-D3 | Network timeout 10 s, then the error card with Try again. | Long enough for a slow 24/5 feed, short enough that a frozen skeleton never sits there "forever" (the reported bug). |
| V2-D4 | Ladder and profile bars use a square-root scale. | The King's −$146M otherwise flattens every other strike to a hairline. |
| V2-D5 | Header fitting is ViewThatFits with 3 tiers (wordmark → monogram → dot-only feed). | Keeps all four controls reachable at xxxLarge without truncation. |
| V2-D6 | Signals and Trades follow the global symbol picker. | One picker, one meaning; the empty copy names the symbol. |
| V2-D7 | Context drops constituents and futures mapping (pending questions.md 1–2). | SPY/QQQ/IWM-only rule; Skeleton trades the ETFs. |
| V2-D8 | P&L shows only 1-contract fields (*_1c); split-position fields are dropped. | Skeleton trades 1 contract per signal; no partial exits. |

v1 D1–D7 still apply (phase pill tones, long-press split, R/R default Put on a negative-GEX King, stale straddle hidden after 15 min, replay over all cached captures, king trail hidden).

## 13. Screenshots (440×956 pt @3x, mockups-v2/screenshots/)
01 Live overnight SPY · 02 Header at xxxLarge (Live) · 03 Gamma Map · 04 Signals · 05 Trades empty · 06/07 Trades demo open/closed · 08 More list · 09/10 P&L empty/demo · 11 Shadows · 12 Unusual options · 13 Belief · 14 Review · 15 Learning · 16 Research · 17 Strategy book · 18 Context · 19 Loading · 20 Timeout → error · 21 Error · 22 Empty · 23 Demo · 24 After hours · 25 QQQ demo badge · 26 Gamma at xxxLarge · 27 Context at xxxLarge · 28 Settings sheet · 29 Live scrolled (levels + profile) · 30 Belief scrolled (landing zone) · 31 Context scrolled (closing map + tape) · 32 Header at xxxLarge (Trades).

## 14. Open questions
See mockups-v2/questions.md (7 items, one line each). None blocks the build; each has a shipped default in this handoff.
