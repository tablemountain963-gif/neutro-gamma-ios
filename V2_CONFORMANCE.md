# DesignBot v2 conformance

Reference stills: `mockups-v2/screenshots` in design-v2 (32 images, 440×956). Compared with the SwiftUI screens, not with the web dashboard. Gold is `#D4AF37` for brand and selection. Teal and crimson carry direction. The header is one market pill and one feed pill. A live load that produces nothing for 10 seconds becomes the timeout card with Try again.

| Reference | Status | How it differs |
|---|---|---|
| 01 Live overnight SPY | differs | Header pills match. The hero is missing the full change line with the prior-close date, and key levels are a list rather than the 2×2 tiles. The dock is in the page column, not a floating glass capsule. |
| 02 Header at xxxLarge, Live | differs | There is no monogram fallback when the type size grows. The wordmark and both pills stay on one row. |
| 03 Gamma Map SPY | differs | Key pills, sqrt bars, spot divider, and the touch column are there. The ladder does not switch between a Net gamma segment and a Delta-adjusted segment; both columns stay on screen. |
| 04 Signals SPY | differs | Cards have the setup, reason, alignment, RVOL, and entry/stop/target. They are not the reference trio with an alignment meter and a reward-to-risk line. |
| 05 Trades empty | matches | Empty title and the index-only explanation match the reference. |
| 06 Trades demo, open | differs | Open rows show entry, mark, peak, and P&L. They do not use the reference contract chip and stop-to-target rail. |
| 07 Trades demo, closed | differs | Closed rows filter to SPY, QQQ, and IWM and open a detail sheet. The reference summary strip (net, wins, size) is not on this screen. |
| 08 More list | differs | The three groups, titles, chevrons, and live one-line summaries are there. Every row uses the same icon tile. |
| 09 P&L empty | matches | The empty title and the one-contract explanation match. |
| 10 P&L demo | differs | The gold equity curve, win count, and per-symbol totals are there. Profit factor, per trade, and max drawdown tiles are not. |
| 11 Shadows | differs | Today net, each exit and entry, and the read-only profile are there. The reference also shows average win and loss, a review date, and a by-setup section. |
| 12 Unusual options | differs | Scanner state, mid versus ask-bid, profiles, index symbols, and daily bars are there. The honest ask-bid card is not gold-rimmed, and missed-winner dollars are not a separate line. |
| 13 Belief SPY | differs | Regime odds, thesis, landing numbers, and defense are there. The landing rail, confirmed badge, and services rows (quote feed, reasoner, flow budget) are not. |
| 14 Review | differs | What happened, the pass/fail bar, and the game plan are there. Self-review history tiles are not. |
| 15 Learning | differs | Hit rate, by source, index ideas, and the brief are there. The hit-rate ring and the 30-minute replay bars are not. |
| 16 Research | differs | AUC, monthly folds, early warning, forward links, and live scores are there. The session date strip and the "not significant" badge are not. |
| 17 Strategy book | differs | Regimes, questions, audit, and OPRA are there. The mode / forward-days / ready strip is not. |
| 18 Context SPY | differs | Zones, implied vol, closing walls, and off-exchange tape are there, and futures are omitted. The reference rank tile and "same day / next day" expiry label are not. |
| 19 Loading | differs | The feed pill says Connecting. The screen does not draw the reference skeleton blocks. |
| 20 Timeout | matches | The title, the 10-second explanation, the mono timeout line, and Try again match. |
| 21 Error | differs | Offline uses the feed pill and a banner. The reference crimson "Can't reach Neutro" card is not a separate state. |
| 22 Empty Live | differs | The empty line says the capture is missing. It does not use the reference "No capture yet for SPY" card. |
| 23 Demo on Live | differs | The feed pill says Demo data and the banner says to turn it off in Settings. The hero has no separate Demo badge. |
| 24 After hours | matches | The market pill and the after-hours banner use the reference copy. |
| 25 Live QQQ, demo badge | differs | QQQ is selectable and labeled as the Invesco ETF. The capture is not badged Demo on the hero itself. |
| 26 Gamma at xxxLarge | differs | The ladder does not drop the DAG column or stack the key pills when the type size grows. |
| 27 Context at xxxLarge | differs | Context scrolls, and the type does not follow the reference stacking rules. |
| 28 Settings | differs | Sign-in, demo, mute, and haptics are in the sheet. The reference row layout and copy are tighter. |
| 29 Live, scrolled to levels | differs | Levels, the price chart, the gamma profile, and positions are on the page. The 2×2 level tiles from the reference are not. |
| 30 Belief, scrolled | differs | Thesis kills and the landing numbers scroll with the page. The reference landing rail is not drawn. |
| 31 Context, scrolled | differs | The tape line includes off-exchange share, average size, and VWAP. The reference splits those into tiles with the 20-day z-score. |
| 32 Header at xxxLarge, Trades | differs | Same as 02: no monogram tier, so the header does not shrink the way the reference does. |

## Counts

| Status | Shots |
|---|---|
| matches | 4 |
| differs | 28 |

4 of 32 reference shots match. The other 28 share the v2 palette, the single market pill, the single feed pill, and the 10-second timeout, and they still differ in layout, type scaling, or a section the reference draws and this build does not.
