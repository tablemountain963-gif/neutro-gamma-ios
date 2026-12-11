# SWIFTUI_HANDOFF: Neutro Gamma iOS, Gamma Map + Live Map (+ More, Settings, strike sheet)

**Source of truth.** The real SwiftUI app lives in the private repo `tablemountain963-gif/neutro-gamma-ios` (PR #1) and is not on this box. This handoff (with `mockups/index.html`, `mockups/data.json` and `mockups/screenshots/`) is the source of truth for that build. The repo was not cloned or touched.

Canvas: iPhone 17 Pro Max, 440 x 956 pt, safe area top 62 / bottom 34. Reference build: `phase2-design/mockups/index.html` (open via `python3 -m http.server`; `?state=live|stale|closed|loading|empty|error`, `#gamma|#live`). Screenshots: `mockups/screenshots/01..27`. DES-1 demo params: `?flip=none` (no flip: Flip divider hidden, key pill and tile show a dash), `?em=1` (fresh EXAMPLE straddle, EM shown), `?em=stale` (EXAMPLE straddle captured 20 min ago: EM hidden). Data: `mockups/data.json` is the **real** 9:15:16 PM ET capture (a TickResponse), decodable by Models.swift as is. Every ladder row in the prototype was checked against `GammaStrikeRow.build`. Numbers are SF Mono tabular; the prototype used Inter/Geist Mono only as Linux stand-ins.

## 1. Tokens

### Colors
| Token | Hex | Use |
|---|---|---|
| canvas | #000000 | app background (true OLED black) |
| s1 | #0E1014 | cards, sheets, pills, segmented track |
| s2 | #15181E | raised: selected segment, inner tiles, toasts, close button |
| hair | #262A34 | all borders, 0.5 pt |
| hair2 | #3A4152 | sheet grabber, dashed zero lines, crosshair tag border |
| t1 / t2 / t3 | #F2F4F8 / #A3A9B6 / #6B7280 | primary / secondary / tertiary text |
| sky | #0EA5E9 | accent, spot divider, call wall, positive bars |
| teal | #2DD4BF | positive text on hero, sparkline up, regime POSITIVE |
| emerald | #10B981 | LIVE, ▲ deltas, toggle on, lag ok |
| crimson | #F43F5E | King row, NEGATIVE GAMMA, negative bars, tile accents |
| coral | #FB7185 | negative text, ▼ deltas, sparkline down |
| amber | #F59E0B | OVERNIGHT / CLOSED / PRE / AFTER HOURS, KF letters, STALE |
| flipAmber | #FBBF24 | "⇄ flip" delta text |
| newBlue | #0284C7 (chip) / #38BDF8 (usd text) | NEW delta |
| posNum / negNum | #9FE7DD / #F3B4BF | ladder GEX and DAG numbers, positive / negative |
| flipPill | #1F2430 | Flip divider pill fill (border hair2) |

```swift
import SwiftUI
extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255, opacity: opacity)
    }
}
enum NG {
    static let canvas = Color(hex: 0x000000), s1 = Color(hex: 0x0E1014), s2 = Color(hex: 0x15181E)
    static let hair = Color(hex: 0x262A34), hair2 = Color(hex: 0x3A4152)
    static let t1 = Color(hex: 0xF2F4F8), t2 = Color(hex: 0xA3A9B6), t3 = Color(hex: 0x6B7280)
    static let sky = Color(hex: 0x0EA5E9), teal = Color(hex: 0x2DD4BF), emerald = Color(hex: 0x10B981)
    static let crimson = Color(hex: 0xF43F5E), coral = Color(hex: 0xFB7185), amber = Color(hex: 0xF59E0B), flipAmber = Color(hex: 0xFBBF24)
    static let newBlue = Color(hex: 0x0284C7), newText = Color(hex: 0x38BDF8)
    static let posNum = Color(hex: 0x9FE7DD), negNum = Color(hex: 0xF3B4BF), flipPill = Color(hex: 0x1F2430)
    static let hairline: CGFloat = 0.5
}
extension Font {
    static func ui(_ s: CGFloat, _ w: Font.Weight = .regular) -> Font { .system(size: s, weight: w) }
    static func mono(_ s: CGFloat, _ w: Font.Weight = .regular) -> Font { .system(size: s, weight: w, design: .monospaced).monospacedDigit() }
}
```

### Type scale (pt, weight, tracking)
Hero price SF Pro 58/600, tracking −1.6, tabular. Hero change 15/600 mono. Tile value mono 24/600 (−0.6). Strike (ladder) mono 15/600; strike on King row 13/700 in a pill. Ladder GEX mono 15/700 (tracking −0.3); DAG mono 13/600; delta line mono 11/400; TOUCH mono 13/400. Row caption (CALL WALL, merged badge) mono 8/700 tracking 0.3. Key pill caption 9.5/700 tracking 0.8 (t3), value mono 13/600. Column header 9.5/700 tracking 0.7 (t3). Pills 11.5/600. Card label 11/600 UPPERCASE tracking 0.9 (t3). Body 15, secondary 12–13. Sheet title mono 22/700. Dock label 10/600.

### Spacing, radii, lines, materials
Page gutter 14 (Live Map) / 8 (ladder) / 12 (header). Card radius 20, tile 20, regime 14, segmented 10 (inner 8), pill 13 (height 26), key pill 10, row 8, sheet 28 top corners, dock 32, snap chip 18, tile-in-sheet 14. Borders 0.5 pt `hair`. Dock material: `.ultraThinMaterial` forced dark, tinted `rgba(21,24,30,0.62)`, 24 blur, hairline 0.5 white 8%. Appbar and Gamma header: black at 92–94% over the content (no blur). Glow: spot line shadow sky 0.9 radius 10 plus sky radius 2. Scrim black 55%.

## 2. Screens (pt at 440 x 956)

Shared **AppBar** (y 62–108, h 46, px 14, spacing 8): symbol segmented (x14, 160 x 32: SPY QQQ IWM, 13/600, padding 11 x 5, selected bg s2 with inner 0.5 #333846) · Spacer · MarketPill (26 h) · LagPill (26 h) · mute button 30 x 30 circle (s1, hairline, 16 pt symbol `speaker.wave.2.fill` / `speaker.slash.fill`). Bottom hairline.

**Gamma Map** (launch tab, `tab-gamma`): 
- Header block y 108–201 (h 93, black 94%, hairline bottom): banner slot (only for stale / closed / error, margin 0 12 8, radius 12, text 12.5, padding 8 x 12) · KeyPills row (y 117, h 41, px 12, gap 6; SPOT ≈137 wide with +0.18% in emerald 11, FLIP / CALL / KING share the rest ≈ 88–97 each; pill padding 8 x 5, radius 10) · ColumnHeader row (y 165, h 35): ALL|KEY mini segmented (x12, 120 x 24, radius 8, buttons 10/700 padding 6 x 3) then headers "NET GEX · Δ" (x132), "DAG · Δ" and "TOUCH" right-aligned (DAG column ends x384, TOUCH x428).
- Ladder ScrollView from y 201 to the screen bottom (content extends under the dock; `.contentMargins(.bottom, 110, for: .scrollContent)`), horizontal inset 8.
- Row (h 50, radius 8, padding l6 r4): col1 118 (strike + caption), col2 flex (GEX 15 + delta line 11, left-aligned at x132), col3 104 right (DAG 13 + delta), col4 44 right (TOUCH). K and C rows have a 3 pt leading edge (inset top and bottom 6, crimson / sky).
- Divider rows h 24: spot (line 1.5 pt sky with glow, pill at x14: mono 12/800 black on sky, padding 9 x 3, radius 9, text "▶ 722.45") and flip (1 pt dashed #6B7280, pill flipPill with hair2 border, mono 11.5/600, "Flip 728.37").
- SnapToSpot chip: 125 x 36, trailing 14, y 810 (bottom 118 above the screen bottom), radius 18, sky 12.5/600, blur 18, appears when the spot divider is outside `[top+40, bottom-150]` of the ladder viewport.
- Dock: x14, y 856–920 (h 64, bottom 36), 5 items each 54 h radius 26, symbol 22 + label 10/600; selected = white 7% fill, t1 label, sky symbol. Home indicator is system.

**Live Map** (`tab-live`): ScrollView y 108→956, padding 14 / 14 / 130 bottom.
- HeroCard x14 y122 w412 h ≈361: padding 16; row: "SPY · 0DTE" label 11/600 (x31,y139) and right text "capture 9:15:16 PM ET · 7s ago" 12 t3; price 58/600 (y163, h58); change row (y227): "+1.31 +0.18%" 15/600 emerald (or coral) + "vs 721.14" t2; RegimeBanner (y258, h≈71, radius 14, crimson 8% fill, 0.5 crimson 28% border): "▼ NEGATIVE GAMMA" 12/700 tracking .8 crimson + playbook sentence 12.5 t2; Sparkline (y341, h112); axis (y457, 10.5 t3: first bar time, "drag to scrub", capture time).
- Bento 2 x 2 (y493, gap 10): tile 201 w, h 101 (116 for the Flip tile because of the extra line); padding 14; leading accent bar 3 x (h-28) inset 14. Tiles: Net GEX, Net DAG, Flip, King Node. Tile = label, value mono 24/600, subtitle 12 t2, optional 10.5 t3 line.
- KeyLevels card (radius 20, padding 14/16): rail (h58): track 2 pt hair, markers CW (sky), FLIP (#9CA3AF), SPOT (white), KING·PW (crimson) placed at pct=(k-lo)/(hi-lo), alternating above/below; end labels lo/hi strikes 10.5 mono t3. Below, rows h 39 (name 13 t2 w104, strike mono 14/600 + badge, distance "+5.55 · +0.77%" mono 12.5 right, chevron). Rows: Call wall, Flip, King · Put wall (single merged row).
- FeedChips (wrapping, gap 6): ENGINE ON (emerald dot) / ENGINE OFF, overnight label chip (amber, wraps), ITM n/target/min and feeds chips **only when tick.itm / tick.feeds.stale_n exist** (RTH); otherwise a grey "ITM budget · n/a overnight" chip.

**More sheet** (height 424, grabber, radius 28): header "More" 22/700 + gear (Settings) 30 circle + close; 3-column grid, gap 10, padding 18, button h 92 radius 18 (s2, hairline, 24 pt SF Symbol t2, label 12.5/600). Order and exact names: **Shadows, UOA, P&L, Learning, Research, Belief, Review, Book, Context** (TABS_INVENTORY minus the dock; no "Bot"). Tap pushes the tab placeholder (title + "moves from the web dashboard in a later batch").

**Settings** (pushed from the More gear; back "‹ More" sky): large title 30/700; card 1 "Ladder bar scale": segmented Linear | Square root (x31, 378 x 38, radius 10, inner buttons 32 h), preview card with three bars from the live rows (715, 717, 720) showing |GEX| ÷ largest and the resulting % (linear 100 / 6 / 4, sqrt 100 / 25 / 20). Card 2 rows (min h 52): Sound toggle (bound to the same mute state as the top-bar button), Haptics toggle, Change baseline "5 min" (read-only, `hist.snaps.m5`). Toggle 51 x 31, on = emerald. **Persist** with `@AppStorage("ng.barScale")` ("linear" default, "sqrt"); the ladder reads it and redraws.

**Strike sheet** (tap a ladder row): detents `.height(478)` (medium) and `.height(880)` (large), top radius 28, background s1, hairline top #2E3340, scrim 55%, drag grabber 38 x 5 at y +8, drag down > 110 closes, drag up > 60 expands. Header (h46): strike mono 22/700 + badge(s) + "0DTE" 13 t3 · distance "−7.45 pts · −1.03%" mono 13 t2 · close 30 circle. Body padding 18: 2 x 2 tiles (Net GEX, Net DAG, Call OI, Put OI; h56, radius 14, label 11, value mono 17/600 tinted neg/pos) · Quotes header: "QUOTES · 715C / 715P" + StaleChip "STALE · as of 3:59 PM ET" (amber 10/700 in 8-radius capsule) · table (Bid, Ask, Mid, IV, Delta, Gamma, Theta, Volume, Open int.; row h≈32, label t2 13, values mono 13 t2 at 72% opacity while stale) · "Net GEX vs earlier snapshots" table (Close 4:01 PM, 1 h 8:15 PM, 5 min 9:09 PM; then-value mono 13 + change glyph) · "5-min heat history" EmptyStrip (dashed hair2 border radius 14, 48 faint ticks, text "No 5-min columns overnight. Options are closed, so history resumes at the 9:30 AM open.") · footnote 10.5 t3 (capture time, quote time, "Vanna and Charm are not in Phase 1").

## 3. Data mapping (Models.swift)

| UI | Source |
|---|---|
| spot | `Capture.spot` (= `tick.spots["SPY"].p`, `spot_src` rh-24_5 overnight) |
| capture time / age | `Capture.capturedAt` (ms), age = now − capturedAt |
| Net GEX tile | `Capture.netGex` (−199,235,488) through `Fmt.cg` |
| Net DAG tile | `Capture.netDa` (−51,291,400) |
| regime | `GammaRegime.from(netGex:)` (≤ 0 is negative) |
| King / Floor / Ceiling / Gate | `GammaMath.levelsOf(rows, spot, window: 1.5 * em)` on `Capture.chart` (`ChartRow.gex`); badges via `StrikeBadge` (K, C, F, G) |
| Call wall / Put wall | `Capture.levels.zeroDte.callWall / putWall` (`Wall.strike, .gex`) |
| merged badge | `putWall.strike == King strike` then one "KING · PUT WALL" plus the K/F letters ("· KF") |
| Flip | single value, bound to **`GET /api/gmap/[sym]` → `levels.flip`** (Neutro, DES-1). Next to it a small source tag (8.5 pt, t3, hairline border) shows gmap top-level `flip_src`, either "0DTE re-priced" or "0DTE cumulative". `Capture.flip` (`cap.flip`) is the cumulative crossing and is **null** in this capture; never show it as "Flip". **When there is no flip (`levels.flip` null), hide the Flip divider**; the FLIP key pill and the Live Map Flip tile show "—" with no source tag (`?flip=none`). 728.37 in the prototype is the spec value (`_design.flip`) and carries an EXAMPLE tag on the divider, the key pill and the tile until the real `levels.flip` is wired. A chain re-priced zero gamma (`state.zeroGamma`) may only be labelled "Zero γ (chain)" (NEUTRO_REVIEW §4) |
| ladder rows | `GammaStrikeRow.build(cap:spot:closeMs:now:iv:em:rangePct: 0.0175,baseline: hist.snaps.m5.rows, flip:)`; fields `strike, badgeText, gex, da, gexChange, daChange, touchText` |
| ladder items (dividers) | `GammaMarkers.layout(strikesDescending:rangePct: 0.04)` gives strikes + one SPOT + one FLIP (flip omitted if null or > 4% from spot; null = no `levels.flip`, see Flip row) |
| TOUCH | `GammaMath.touchProb(spot, level, iv: iv_touch, t: yearsToClose(closeMs, now: capturedAt))`. **Poll `GET /api/gmap/[sym]`**: `iv_touch`, `iv_touch_src`, `touch_lambda` and `close_ms` are top-level there, and per-level touch odds are in `touch` (Neutro, DES-1). TickResponse does not need them. The prototype draws TOUCH with an example iv 0.16 and close 12/9 16:00 ET |
| delta line | `GammaChange.calc(now:base:floor:)` with floor = 1% of the largest |baseline| of that column; `.pctText`, `.usdText`; kinds `ChangeKind` up/down/flat/new/flip |
| Call OI / Put OI | `ChartRow.coi / poi` |
| snapshot table | `Hist.snaps.close / h1 / m5` (`rows[strike] = [gex, da]`, `t`) |
| heat history | `Hist.cols` (empty overnight = EmptyStrip state) |
| quotes | **Shipping state: "—" for bid/ask/mid/spread plus the STALE chip.** No route serves per-strike bid/ask (Neutro, DES-1); a new endpoint would need Skeleton. The strike sheet and the R/R sheet keep this state. `_quotes.options_by_strike` is a prototype extra (ITMatrix chain recorded 15:59:47 ET, labelled "as of 3:59 PM ET") and is not a feed |
| market pill | `MarketCalendar.sessionOf(now)` plus `tick.overnight.on` (see 4) |
| lag pill | `TelemetryHeader.make(tick:serverTs:recvAt:...)`; severity >30 bad, >8 warn |
| ENGINE chip | `tick.overnight.on`; label chip `tick.overnight.label` |

**Hero day change.** Compute `spot − priorCloseRef` from **our own prior close** (the `TickerSummary.priorClose` slot, but fed from a published prior-session last regular bar / Tradier prevClose = **721.14**), **not** from ITMatrix `state.priorCloseSpot` (728.08, about 7 pts off; NEUTRO_REVIEW §3). The unmodified `TickerSummary.make` would show −5.63 instead of +1.31. **Unreliable state (DES-1):** no correct prior-close field exists yet; `TickerSummary.priorClose` and ITM `prior_close_spot` carry the buggy ITM value, and the fix is waiting on Skeleton. So the hero keeps the number (+1.31, +0.18%) but draws it in amber (opacity .85) and adds a subtle amber chip "prior close unverified" (9.5 pt bold, amber text, 40% amber border, 8% amber fill) after "vs 721.14"; the change row's accessibility label reads "Day change +1.31 (+0.18 percent), prior close unverified". I kept the number with an amber caveat rather than "—" so its size and direction stay visible. the field name will be supplied by Neutro when the backend fix lands. Sparkline colour and the dashed prior-close line use the same value. Session H/L 725.82 / 719.36 (Tradier).

**Capture vs spec.** The spec's −150.54M at 715 and 11.25M at 728 are from about 18:31 ET; this capture (21:15:16 ET, not 21:25:16) has −146.33M and +11.58M. King = Put wall = Floor = 715 (expected, NEUTRO_REVIEW §6).

## 4. Components (name, props, states, interactions)

**MarketPill** `(market: MarketStatus, engineOn: Bool, overnightLabel: String?)`. Text/colour: open → "LIVE" emerald + pulsing dot; else engineOn → "OVERNIGHT" amber; else closed → "CLOSED", pre → "PRE-MARKET", after → "AFTER HOURS" (amber, static dot). Tap: toast (overnight label, or "Market closed"). Never emerald outside RTH.

**LagPill** `(lagS: Int?, severity)`. "6s", dot emerald (≤ 8), amber (> 8), coral pill (> 30), grey "—" when nil (closed). Tap: toast "Tick lag 6s · capture 9:15:16 PM ET · 7s ago". In RTH when lag > 15 s: one `.warning` notification haptic and a pulse (Module 4 §2.7).

**KeyPill** `(title, value, target)` x4: SPOT / FLIP / CALL / KING. Tap: scroll the ladder to that strike or divider (anchor .center) + light impact haptic. Value tokens: "722.45 +0.18%", "728.37", "728 C" (sky C), "715 KF" (amber KF). States: loading (skeleton 41 h), no value "—".

**GammaLadderRow** `(row: GammaStrikeRow, barScale, maxAbs)`. States: default, key (K/C accent edge), hover (white 7% while scrubbing), highlight (white 14% to 0 over 1.1 s after a pill jump), filtered out (KEY mode). Left cell: plain strike, or K row: strike in amber pill (13/700, bg amber 16%, radius 6) with caption; C row: strike + sky "C" chip (10/800, bg sky 18%) with caption "CALL WALL"; **merged King row (715): strike pill without letters + one caption badge "KING · PUT WALL · KF"** (8/700, coral, bg crimson 14%, 0.5 crimson 40% border, radius 5); if the put wall differs from King draw "KING" and "PUT WALL" captions separately. GEX colour: K row crimson, C row sky, else posNum / negNum. Delta line formats: `▲ +6.7% +485,671` emerald; `▼ −3.1% −4.67M` coral; `· 0%` t3; `NEW` chip + usd in #38BDF8; `⇄ flip −2.40M` flipAmber. TOUCH opacity = 0.45 + 0.55 p; "—" at 40% when nil. Tap opens the strike sheet with a **light impact**.

**LadderBar**: leading-anchored rounded rect behind the row: width = w x rowWidth, w = |gex| / max(1, max |gex| over rows currently shown); if barScale == sqrt then w = sqrt(w). Fill positive sky opacity 0.15 + 0.13 w, negative crimson 0.15 + 0.17 w.

**KEY filter** keeps a row if |gex| ≥ 4% of Σ|gex| (all 25 rows), or it has a badge, or it is the call/put wall, or |strike − spot| ≤ 1.6, or its gex/da change kind is new/flip. Toggling re-centres on spot without animation.

**SpotDivider / FlipDivider**: as in section 2. Not tappable; VoiceOver reads them.

**CrosshairScrub**: long-press 0.38 s on the ladder (cancel if moved > 8 pt first) locks scrolling, shows a 1 pt white 55% line across x10–430 at the row's mid and a tag at its right, 30 pt above: "−7.45 pts / −1.03% to 715 KF" (mono 11.5, s2, hair2 border, radius 9). Row changes fire `UIImpactFeedbackGenerator(.rigid)` intensity 0.45. Release unlocks scroll and removes the line.

**HeroCard / Sparkline**: bars from `/api/data` bars_1m (RTH) + a dashed tail to the capture spot (overnight). Line colour teal when spot ≥ prior close else coral; gradient fill 28% to 0; dashed prior-close line (#3A4152, 3-4). Drag scrubs the nearest point (tag above: price, delta vs prior close, time, "overnight" for the tail) with a light selection haptic per point change (`chartXSelection`).

**KPITile** `(title, value, subtitle, accent, target?)`: tap jumps to the Gamma Map at that level (Net GEX/DAG: spot). Flip tile subtitle: "+5.92 pts · above spot", 2nd line: the small source tag from gmap `flip_src` ("0DTE re-priced" / "0DTE cumulative") plus an EXAMPLE tag while 728.37 is the spec value; value "—" and no tags when there is no flip.

**StrikeSheet** states: default (above), large, quotes unavailable ("—" cells), no snapshot (omit a row). **StaleChip** appears whenever `quoteAt` is older than 60 s or the market is not RTH.

**Banners** (Gamma Map and Live Map, above KeyPills): stale (lag > 30: coral, "Feed stale · last tick 41s ago. Showing the last capture (41s ago)."), closed (amber, "Market closed · last capture 9:15:16 PM ET (4d ago). Levels are for the next 0DTE session."), error (coral, "Gamma map unavailable: HTTP 502. Retry" with a Retry button). **Overnight shows no banner on Gamma Map** (the pill label and Live Map chips carry it).

Other states: **loading** = 14 shimmer rows (h 50, radius 8, 1.4 s gradient sweep s1→#1D2128), hero and tile skeletons; **empty** = centred text "Waiting for the live 0DTE capture for SPY…" (14 t2); **error** keeps the header, empties the ladder.

### Haptics (Module 4, all gated by the Haptics setting and mute where audio applies)
Flip cross: `UINotificationFeedbackGenerator.warning`, +120 ms `UIImpactFeedbackGenerator(.heavy)`. King/Call-wall proximity (≤ 0.15% or 1.00 pt): CoreHaptics triple transient, max once per 3 min per level. New major flow or ⇄ flip over threshold: `.medium` impact. Ladder scrub: `.rigid` 0.45. Symbol switcher: `UISelectionFeedbackGenerator`. Lag / feed watchdog: one `.warning` (Module 4 section 2.7). No other haptic: the earlier KeyPill / row tap (`.light`) and Sparkline scrub (selection) lines were not in spec 04 and are removed.

## 5. Ladder math

- Rows: nearest chart strike to spot ±12 (here 722 → 734…710, 25 rows).
- Spot divider sits between the strikes that straddle spot (723 and 722); flip divider between 729 and 728 for Flip 728.37, only when |flip/spot − 1| ≤ 4%.
- Centering a target (spot by default): viewport = ladder frame; visible height = viewport − 110 (dock allowance); put the target's centre at viewport top + visible/2. In SwiftUI: `ScrollViewReader.scrollTo(id, anchor: .center)` with `.contentMargins(.bottom, 110)`. Initial position and KEY/ALL change: instant; pills / tiles / snap chip: `.easeInOut(duration: 0.35)`.
- Linear is the default scale; sqrt only via Settings. The preview card in Settings must use the same function as the ladder.
- Number format `Fmt.cg`: |v| ≥ 1e6 → "x.xxM" (U+2212 for minus), else full integer with thousands separators.

## 6. Motion and timing
Sheet present/dismiss `.timingCurve(0.22, 1, 0.36, 1, duration: 0.32)`; scrim fade 0.25; toast in 0.25 (out after 1.6 s); toggle 0.2; row highlight 1.1 s; dot pulse 2 s (opacity 1 → 0.35); skeleton 1.4 s; tile press scale 0.98. **Reduce Motion**: no scroll animation, no pulse, static skeleton, sheet cross-fade.

## 7. Accessibility
- Dynamic Type: ladder rows, KeyPills, pills and dock clamp at `.dynamicTypeSize(...DynamicTypeSize.xLarge)` (row height may grow to 60 at xLarge via `@ScaledMetric`); Live Map, sheet, More and Settings allow up to `.accessibility2` and wrap; numbers never truncate (use `minimumScaleFactor(0.8)` only on the TOUCH column).
- Tap targets ≥ 44 pt: 26 pt pills and the 30 pt buttons get `.contentShape(Rectangle())` with 9 / 7 pt invisible padding.
- VoiceOver: row = "Strike 715, King node, Put wall, Floor. Net GEX negative 146.33 million, down 3.1 percent. Delta-adjusted negative 33.07 million. Touch probability 16 percent. 7.45 points below spot." Dividers: "Spot 722.45", "Flip 728.37". Pills: "Market overnight", "Tick lag 6 seconds". Sheet: reads title then tiles; quotes table as rows "Bid, call 10.42, put 1.05" with "stale, as of 3:59 PM ET". Actions: "Scroll to King" on KeyPills; the long-press scrub is also reachable as an accessibility action "Inspect distance" on rows.
- Colour is never the only carrier: ▲/▼/⇄/NEW glyphs, "KING"/"CALL WALL" captions, text pill states. Contrast: t2 on s1 = 8.1:1, t3 on black = 4.3:1, t3 on s1 = 3.9:1 (t3 only for non-essential labels and captions).

## 8. Fixtures and screenshots

| View | Fixture | Screenshot |
|---|---|---|
| Gamma Map, overnight | `mockups/data.json` = `snapshot/SPY_2026-12-08_211516ET_tick_response.json` + extras | 01-gamma-map, 05-gamma-longpress-scrub, 09-gamma-map-sqrt |
| Live Map | same + `_design.bars` (real 12/8 1-min bars) | 02-live-map, 10-live-map-sparkline-scrub, 11-live-map-scrolled |
| Strike sheet 715 (medium / large) | same, `_quotes`, `hist.snaps` | 03-greeks-sheet-715, 04-greeks-sheet-large |
| More / Settings | TABS_INVENTORY.md | 06-more-sheet, 07-settings-linear, 08-settings-sqrt |
| Live (RTH), stale, closed, loading, empty, error | `?state=…` (live uses `_design.live_example` itm/feeds, EXAMPLE) | 12-state-live-gamma, 13-state-stale-gamma, 14-state-closed-gamma, 15-state-loading-gamma, 16-state-empty-gamma, 17-state-error-gamma |

Phase 1 fixtures for other shapes: `phase1/fixtures/api_tick_SPY_with_hist.json` (RTH heat columns), `api_gmap_SPY.json` (iv_touch, close_ms, levels.flip), `SYNTHETIC_api_tick_SPY_overnight.json`. Checks: `mockups/checks.json` (66 checks, all pass, including the DES-1 checks for the flip source tag, the hidden no-flip divider, the unverified day change and the hidden stale straddle).

## 9. Open items for the builder
Answered by Neutro (DES-1, read-only checks) and applied in section 3 and section 10:
- Flip: `GET /api/gmap/[sym]` → `levels.flip`, source tag from `flip_src`; hide the Flip divider when there is no flip.
- Prior close: no correct field yet; `TickerSummary.priorClose` and ITM `prior_close_spot` are the buggy ITM value; the hero shows the amber "prior close unverified" treatment. the field name will be supplied by Neutro when the backend fix lands.
- TOUCH: poll gmap (`iv_touch`, `iv_touch_src`, `touch_lambda`, `close_ms` top-level; per-level odds in `touch`).
- Per-strike bid/ask: no route; shipping state is "—" plus the STALE chip.
- Straddle: gmap top-level `straddle` + `captured_at` (second request); adding it to TickResponse is an optional future change that needs Skeleton.
- Replay trails: flip trail from `state.timeline.points[].flip` / `flip_src`; king trail hidden (a 0DTE king per point needs a backend change waiting on Skeleton).

Design calls delegated by Rudy are recorded in section 11. Still open, not delegated: whether the Call-wall row copies the same level summary as the King row (drawn: yes, one string); see `mockups/questions.md` item 11.


## 10. Module 4 extras: ruler, session phase, replay, level copy / R/R, expected-move bracket

Source spec: `specs/04_AUDIO_HAPTICS_QOL.md`. Reference build: same `index.html`; `?em=1` injects the EXAMPLE straddle (default = real data, EM hidden), `?state=live` puts the clock at 3:42 PM ET so the phase pill is inside a session phase. Screenshots 18..27 (table at the end). Checks: `mockups/checks.json` (66, all pass).

**There is no iOS implementation of any of these on the box** (only `Models.swift` and `NetworkClient.swift`). The only existing analogues are in the web dashboard (read only): `StatusBar.tsx` session label (RTH / PRE / AFTER HOURS / CLOSED), `Dashboard.tsx` GexTimeline scrub with "back to live ×", `CopyText.tsx` / `lib/copy.ts` (clipboard + "Copied …" toast), `GammaLadder.tsx` (`em = straddle || em_1sd || 0.008*S`, never drawn as a bracket; "from spot" only as hover/KPI text). Labels and fields below reuse those and the Phase 1 types; everything else is flagged **(proposed)**.

**Revision round (Module 4 batch, last round).** (1) EM bracket = full ATM straddle mid (722C mid + 722P mid), never 0.8x, labelled “EM ±$x”. (2) Risk/Reward sheet kept: it is spec 04 item 5; bid/ask show “—” until per-strike quotes exist in the feed. (3) Session pill 4:00–4:15 PM ET reads “POST-CLOSE”. (4) Haptics: only the spec 04 signatures plus the one watchdog warning; all proposed extras removed. (5) Contract gaps (straddle in `TickResponse`; King and flip per `TimelinePoint`) were sent to Neutro as backend asks.

**DES-1 feedback round (the one round on feedback).** Neutro answered the data questions with read-only checks; the bindings in section 3 and 10.3 are updated. Rudy delegated the remaining design calls; they are recorded in section 11.

### 10.1 Tokens added
| Token | Value | Use |
|---|---|---|
| em | #A78BFA | EM rail, caps, labels, chip, strike-sheet line |
| emFill / emLine | em at 10% / 35–50% | chip fill, chip and sheet borders |
| emText | #C4B5FD | strike-sheet EM line text |
| phase.sky / mut / amb / neg / idle | sky, t2, amber, coral, t3 | OPEN DRIVE / MIDDAY CHOP / GAMMA ACCEL / POWER HOUR / everything else. Fill 8% and border 40% of the tone; idle = s1 fill, hair border (tones decided, section 11 D1) |
| replay.amber | amber | replay button on, "@ time" chip, header bottom border 60% while replaying, slider thumb ring 3 pt at 50% |
| notch | crimson | King-migration notch on the slider track (not drawn: king trail hidden, section 11 D7) |

### 10.2 Layout (pt at 440 x 956)
- **Tools row** (new, between KeyPills row and column header; `padding 0 12 7`, gap 8, items 24 high): [Phase pill] [spacer] [ReplayButton] [Ruler segmented]. Adds 31 pt to the header.
- **PhasePill**: h 24, radius 12, padding 0 10, 10.5 pt bold, tracking 0.4, 5 pt dot, no tap target growth below 44 (9 pt invisible padding top/bottom).
- **ReplayButton**: h 24, radius 12, padding 0 9, 12 pt clock-arrow icon, "REPLAY" 10 pt bold tracking 0.5, t2; on: amber text, 45% amber border, 8% fill.
- **Ruler** "RAW | Δ FROM SPOT": the existing mini segmented control (2 segments, selected = s2), 10 pt bold; radiogroup, default RAW.
- **Row distance line** (Δ FROM SPOT only): under the strike in the 118 pt strike column, 9.5 pt mono semibold t2, margin-top 1, text `+5.55 pts (+0.77%)` / `−7.45 pts (−1.03%)` (U+2212, two decimals, sign always). Row height stays 50 for all 25 rows; the string fits 118 pt at default size (clamped like the ladder). Computed `(strike − spot)` and `/ spot × 100`; spot is the live spot, or the replayed frame's spot while replaying.
- **ReplayBar** (floating, above the dock): left/right 14, bottom 112, radius 20, padding 10 12, gap 8, fill rgba(21,24,30,.86) + 24 pt blur / 1.8 saturation (`.ultraThinMaterial` on s2 is acceptable), 0.5 pt #3A4152 border. Row 1 chips (horizontal scroll, no indicators): "@ 5:47 PM ET" (amber), "spot 723.45", "net −174.60M" (sky ≥ 0 / coral < 0), "CW 728" (sky), "PW 715" (coral), "flip —" (t3; the flip chip shows `state.timeline.points[].flip` with its `flip_src` tag when the point has a flip; no KING chip, king trail hidden); 11 pt mono semibold, padding 3 8, radius 9, s1 fill, hair border. Row 2: play/pause 34 pt circle (s2), slider (hit 34 pt high, track 4 pt #2A2F3A, thumb 22 pt #F2F4F8 + 3 pt amber ring), time "5:47 PM" 12 pt mono semibold min-width 62 right-aligned, "BACK TO LIVE ×" pill h 26, radius 13, 10.5 pt heavy tracking 0.5 (becomes emerald "LIVE" at the last frame). Bar height 86. While open: snap-to-spot chip moves to bottom 228 and the ladder gets 260 pt bottom padding.
- **LevelMenu** (long press on the King or Call-wall row, or on the KING / CALL KeyPill): w 236, radius 16, #15181E at 96% + 0.5 pt #3A4152 border, shadow 0 18 50 black 70%. Header "715 · KING · PUT WALL · KF" (or "728 · Call wall C"), 10.5 pt bold tracking 0.7 uppercase t3, padding 9 14 7; two 46 pt rows, 14.5 pt semibold, 17 pt icons: "Copy level summary", "Risk / Reward ticket". Anchored under the pressed row, clamped 14 pt from the screen edges. Tap outside dismisses.
- **RiskRewardSheet** (new sheet, 588 pt, same chrome as StrikeSheet): title "715P" + chip "NO QUOTES IN FEED" (amber StaleChip style), Call | Put segmented, quote line "Bid —  Ask —  Mid —  Spread —" (12 pt mono t2). **Bid/ask/mid/spread show "—" until per-strike quotes exist in the feed** (spec 04 item 5 says "pre-filled with that strike's live Tradier bid/ask"; the feed has none, and the strike sheet's 3:59 PM ET recorded chain is a snapshot, not the feed). Entry / Stop / Target show "—" and the four tiles show "—" until a premium is entered, 4 steppers (Entry, Stop, Target premium step 0.05, floor 0.01; Contracts step 1, floor 1; 34 pt circle buttons, value 16 pt mono min 64), 2 x 2 tiles (MAX LOSS coral, REWARD teal, REWARD : RISK "2.00 : 1", BREAKEVEN), footnote 11.5 pt t3.
- **EM rail**: ladder gets 46 pt left padding only while the bracket is shown (rows shift 46 pt right; the strike column keeps its 118 pt). Rail: 42 pt wide at x 0, line 1.5 pt em at x 5 (opacity .85), caps 9 x 1.5 pt, labels at x 10, 8.5 pt mono bold em, three lines "EM / HIGH / 730.35" under the high cap and "EM / LOW / 714.55" above the low cap. Chip "EM ±$7.90 EXAMPLE" in the column-header row, left 206, 8 pt heavy mono, radius 5, em fill 10%, 50% border (EXAMPLE only while the straddle is a design value). Strike sheet gets one line (12 pt, radius 12, padding 8 10, emText on em 8% fill, 35% border): "EM ±$7.90 (EXAMPLE): 714.55 – 730.35 · 728 is inside the priced range (5.55 pts from spot)". The full-straddle bracket spans about 15.8 pt of price (872 px of ladder), taller than the visible ladder (about 624 px), so only one cap is on screen at a time; the chip "EM ±$7.90" stays visible in the column-header row.

### 10.3 Models.swift bindings
| UI | Binding |
|---|---|
| Phase pill | MarketCalendar.sessionOf(now) first (PRE 4:00-9:30, RTH 9:30-16:15, AH 16:15-20:00, else CLOSED; weekends and holidays CLOSED): PRE -> PRE-MARKET, AH -> AFTER HOURS, CLOSED -> CLOSED (tone idle, same words as the web StatusBar). In RTH, ET minutes: 09:30-10:30 OPEN DRIVE, 10:30-14:00 MIDDAY CHOP, 14:00-15:00 GAMMA ACCEL, 15:00-16:00 POWER HOUR / PINNING, 16:00-16:15 POST-CLOSE (idle tone; decided in the revision round). The overnight capture (9:15 PM ET) is after 20:00, so the pill reads CLOSED (idle) next to the amber OVERNIGHT market pill. Tap shows a toast with the window, e.g. POWER HOUR / PINNING · 3:00 PM-4:00 PM ET · closes the phase table at 4:00 PM ET. |
| Ruler | local `@State` enum `RulerMode { raw, spot }` (default raw; not persisted across launches, proposed). Distance = `row.k − spot` with `spot = tick.spot`. Ladder rebuild is pure (`GammaStrikeRow.build` unchanged); only the strike cell differs. Returning to RAW restores byte-identical rows. |
| Replay | cache one `ReplayFrame {t, spot, net, rows:[strike:(gex, da)]}` per capture received during the session (Module 4 2.4); the prototype's 60 frames are real stored overnight captures 4:01–9:15 PM ET (~5.3 min apart). **Range: every cached capture of the session, including overnight** (section 11 D5). Frame i is shown through the same `GammaStrikeRow.build`; the Δ column compares with frame i−1 (as `hist.snaps.m5` does). Walls and King recomputed by `GammaMath.levelsOf` within ±5% of the frame spot. **Trails (DES-1).** `state.timeline.points[]` has `flip` and `flip_src` but no king. Draw the **flip trail from `state.timeline.points[].flip`**, with its `flip_src` as the small source tag on the flip chip; this fixture's points have flip null, so the chip reads "flip —" and the replayed ladder has no flip divider. **King trail: hidden** (no notches on the slider, no KING chip; section 11 D7). gmap `trail[]` does carry a king per capture, but across all expiries with the cumulative flip, and 0DTE strike maps are kept only about 45 min, so it would draw an all-expiries king that reads as the 0DTE king. A 0DTE king per point is a backend change waiting on Skeleton. Last frame = live; `tick` is never mutated. |
| Level copy | string `SPY 0DTE | Spot 722.45 | Flip 728.37 | Call Wall 728 | King 715 (-146.3M)` from `levelsOf` (`Flip n/a` when null; King GEX in millions, one decimal, ASCII minus). Same string from either row or pill. `UIPasteboard.general.string` then toast "Copied SPY 0DTE levels". |
| Risk/Reward | Spec 04 item 5 (kept). Per-strike bid/ask: **not in the feed**, so Bid / Ask / Mid / Spread and the premium steppers show "—" and nothing is pre-filled. No route serves per-strike bid/ask (Neutro, DES-1), so "—" plus the STALE chip is the shipping state; a new endpoint would need Skeleton. When a per-strike quote route exists, pre-fill Entry = ask (then Stop = 50% of entry, Target = 2× entry; `_design.rr_defaults`, EXAMPLE) from `QuotesSnapshot.options_by_strike[k].call/put`. Default side: Put for a negative-GEX King, else Call (decided, section 11 D3). Contracts = 1. Max loss = (entry − stop) × 100 × qty; reward = (target − entry) × 100 × qty; R:R = reward / risk; breakeven = strike ± entry (call +, put −). Touch odds line from `GammaMath.touchProb` row value. |
| EM bracket | **hidden until `GmapResponse.straddle` is a finite number > 0** (`ImpliedMove.straddle` = callMid + putMid at `atmStrike`). `straddle` = **full ATM straddle mid = ATM call mid + ATM put mid (722C + 722P)**, never 0.8×. Label "EM ±$x" (x = straddle, 2 decimals). `high = spot + straddle`, `low = spot − straddle`. Shown-state example: 5.114 + 2.782 = 7.896, displayed ±$7.90, from `_quotes` (ITMatrix 12/9 chain recorded 3:59 PM ET, stale), injected by `?em=1`; high 730.35, low 714.55, so 728 (+5.55) and 715 (−7.45) are both inside. Null / 0 / negative / NaN / string → hidden. **Source (DES-1): `GET /api/gmap/[sym]` top-level `straddle` plus `captured_at`, a second request beside TickResponse.** Staleness is keyed on gmap `captured_at`: when `now − captured_at > 15 min` the straddle is stale and the **bracket is hidden** (same as no straddle: no rail, no chip, no padding shift, no sheet line; section 11 D4). The 15 min threshold is a design choice (`EM_STALE_MIN`), separate from the 15 s feed-lag watchdog. Prototype: `?em=1` = fresh EXAMPLE straddle (shown), `?em=stale` = captured_at 20 min before now (hidden). Adding `straddle` to `TickResponse` is an **optional future change that needs Skeleton**, not a requirement. Overnight with no live quotes the bracket stays hidden. |

### 10.4 States
| Extra | States |
|---|---|
| Ruler | RAW (default, screenshot 01) · Δ FROM SPOT (18) |
| Phase pill | session phase (19, `?state=live`: POWER HOUR / PINNING, coral) · idle: PRE-MARKET / AFTER HOURS / CLOSED / POST-CLOSE (4:00–4:15 PM ET) · overnight = CLOSED idle (01) |
| Replay | closed · open at live (LIVE emerald) · scrubbing mid-session (20) · frame where King moved (21): king trail hidden, no notch and no KING chip, flip chip "flip —" · playing (button shows pause; advances one frame every 140 ms, stops at live) · rows not tappable while replaying (toast "Replay: back to live to inspect a strike") |
| Level menu / copy | menu (22) · copied toast (23) |
| R/R | 715P default put (24) · 728C call (25) · both drawn in the no-quotes state: Bid / Ask / Mid / Spread "—", premiums "—", tiles "—", chip "NO QUOTES IN FEED" · after the user steps a premium in, tiles and breakeven compute (checked) |
| EM bracket | **hidden (screenshot 01, no rail, no chip, no padding shift)** · shown with EXAMPLE full-straddle mid 7.896 = ±$7.90 (26, scrolled to the EM HIGH cap 730.35) · strike sheet 728 inside range (27); 715 is also inside (7.45 < 7.90), checked not shot · recentres on the replayed spot (checked, not shot) · **stale straddle (`?em=stale`, gmap captured_at older than 15 min): hidden, identical to the hidden state** (checked, not shot) |

### 10.5 Interactions
- Ruler: tap a segment; ladder re-renders in place and re-centres on spot (no animation).
- Phase pill: tap = toast with the window (1.8 s); non-interactive otherwise.
- Replay: ReplayButton toggles the bar. Dragging the slider snaps to frames (step 1); each change re-renders ladder and chips and re-centres on the frame's spot. Play advances every 140 ms and stops at the last frame; slider drag or BACK TO LIVE × stops it. BACK TO LIVE × (or closing the bar) restores the live ladder exactly (checked by HTML equality) and clears the amber header border.
- Level menu: **long press 0.5 s on the King or Call-wall row, or on the KING / CALL KeyPill** opens the menu. Long press 0.38 s on any other row keeps the existing crosshair scrub (rigid 0.45 ticks); on King/Call rows the menu wins (decided, section 11 D2). Copy → clipboard + toast; R/R → sheet for that strike (nothing pre-filled while quotes are absent).
- R/R: Call | Put switch resets entry/stop/target to — (it would re-pull that side's quote once quotes exist); steppers ±0.05 (premiums, floor 0.01) and ±1 (contracts, floor 1); all four tiles recompute live.
- EM rail: tap = toast "EM ±$7.90 · High 730.35 · Low 714.55 · 722C+722P mid (EXAMPLE)" (drop "(EXAMPLE)" once real). The rail does not intercept row taps outside its 42 pt.

### 10.6 Haptics
Only the signatures spec 04 names, plus the one feed-watchdog warning (Module 4 section 2.7). All gated by the Haptics setting.
- Zero-gamma flip cross: `UINotificationFeedbackGenerator.warning`, then +120 ms `UIImpactFeedbackGenerator(.heavy)`.
- King / Call-wall proximity (spot within 0.15% or 1.00 pt): CoreHaptics triple transient, max once per 3 min per level.
- New major flow / regime flip on a strike (NEW or ⇄ flip over threshold): `UIImpactFeedbackGenerator(.medium)`.
- Scrubbing across strikes: `UIImpactFeedbackGenerator(.rigid, intensity: 0.45)`.
- Symbol switcher SPY / QQQ / IWM: `UISelectionFeedbackGenerator.selectionChanged()`.
- Feed watchdog (lag > 15 s in market hours): one gentle warning haptic.

The Module 4 extras (ruler toggle, replay step / play / back to live, level menu, copy, R/R steppers) have **no haptic**. The proposed extras from the previous round are removed from the prototype (no haptics log remains) and from this handoff.

### 10.7 Accessibility
- Ruler: `accessibilityLabel("Ladder distance mode")`, picker semantics, values "Raw strikes" / "Distance from spot"; each row VoiceOver string gains ". 5.55 points above spot, plus 0.77 percent" in Δ mode (already present in RAW per section 7).
- Phase pill: "Session phase, power hour pinning, 3 PM to 4 PM Eastern"; idle states read "Market closed" / "After hours" etc. Not colour-only (text label).
- Replay: slider is an adjustable element, value "5:47 PM, frame 41 of 60", increment / decrement move one frame, the flip chip reads "flip 728.37, 0DTE re-priced" when the timeline point has a flip, else "flip not available". No king trail is announced (hidden). Play button label "Play replay" / "Pause replay". **Reduce Motion**: play still steps frames but with no auto-centre animation (already instant) and no pulse.
- Level menu: accessibility custom actions "Copy level summary" and "Risk reward ticket" on the King / Call row so VoiceOver users do not need the long press.
- R/R: steppers are `Stepper`-style adjustable elements with labels "Entry premium, not set" while "—"; tiles read "Max loss 53 dollars". Dynamic Type: sheet allows up to `.accessibility2`; ReplayBar and tools row clamp at `.xLarge` (chips scroll horizontally).
- EM rail: `accessibilityLabel("Expected move bracket, EM plus or minus 7.90 dollars, high 730.35, low 714.55")` once on the rail; caps and labels hidden from VoiceOver. Violet: em #A78BFA on black 7.7:1, on s1 7.0:1; emText #C4B5FD on its 8% fill 9.3:1.

### 10.8 Screenshots (mockups/screenshots/)
| # | File | Shows |
|---|---|---|
| 18 | 18-gamma-map-delta-ruler.png | Δ FROM SPOT ruler on all rows |
| 19 | 19-phase-pill-power-hour.png | ?state=live, POWER HOUR / PINNING pill and its window toast |
| 20 | 20-replay-mid-session.png | ReplayBar open at 5:47 PM ET, amber header |
| 21 | 21-replay-king-migration.png | frame where King moves; king trail hidden (no notch, no KING chip); flip chip "flip —" |
| 22 | 22-level-menu-king.png | long press on 715, LevelMenu |
| 23 | 23-level-copied-toast.png | "Copied SPY 0DTE levels" |
| 24 | 24-rr-ticket-715p.png | R/R sheet 715P, bid/ask "—" (no per-strike quotes in feed) |
| 25 | 25-rr-ticket-728c.png | R/R sheet 728C, bid/ask "—" |
| 26 | 26-em-bracket-shown.png | ?em=1, EM rail, EM HIGH 730.35 cap and chip "EM ±$7.90 EXAMPLE" (full straddle mid) |
| 27 | 27-em-strike-sheet-inside.png | strike sheet 728 with the "EM ±$7.90" inside-range line |
Hidden EM state = screenshot 01 / 18 (no rail, no chip, unchanged padding).

## 11. Decisions (DES-1 feedback round)

Reversible design calls delegated by Rudy, plus the two choices the data answers left to me.

| # | Decision | One-line reason |
|---|---|---|
| D1 | Phase pill colours: keep OPEN DRIVE sky, MIDDAY CHOP grey (t2), GAMMA ACCEL amber, POWER HOUR / PINNING coral; idle states (PRE-MARKET, AFTER HOURS, CLOSED, POST-CLOSE) muted t3 | Uses only existing tokens and reads as rising intensity through the day. |
| D2 | Long-press split: King and Call-wall rows and the KING / CALL key pills open the level menu (0.5 s); every other row keeps the crosshair scrub (0.38 s) | Spec 04 item 5 names exactly those two levels for copy and the R/R ticket, and the scrub stays on the other rows. |
| D3 | R/R default side: Put when the strike is a negative-GEX King, else Call | A negative-GEX King is the level that pulls price below spot, so the put is the side that level is about; switching side is one tap. |
| D4 | Stale straddle: hide the EM bracket when now − gmap `captured_at` > 15 min | A stale expected move drawn as live would mislead; hiding matches the existing "hidden until a straddle exists" rule. 15 min is my threshold. |
| D5 | Replay range: all cached captures of the session, including overnight (prototype 4:01–9:15 PM ET) | Skeleton's trading window starts at 6:30 PM ET, so an RTH-only slider would drop the part he trades. |
| D6 | Prior close: keep the day-change number, turn it amber and add an amber "prior close unverified" chip (not "—") | Size and direction stay readable while the caveat is explicit; swap in the verified field when Neutro supplies its name. |
| D7 | Replay king trail: hidden (no notches, no KING chip); flip trail from `state.timeline.points[].flip` / `flip_src` | gmap `trail` king is across all expiries and would be read as the 0DTE king; a 0DTE king per point needs a backend change waiting on Skeleton. |
