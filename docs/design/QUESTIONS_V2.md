# questions.md (DES-2), one line each, for the spec owner

1. Context "constituents" (NVDA, MSFT, AAPL, AMZN…) is dropped because the app is SPY/QQQ/IWM only. Should it come back as an "Index heavyweights" card with an explicit exemption from the ticker rule?
2. Context futures mapping (MES/MNQ zone prices, ETF↔futures ratio, CNBC 10-min-delayed futures) is dropped because Skeleton now trades the ETFs only. Confirm, or say if he wants futures equivalents as a secondary line.
3. Signal "why" strings mix prose with engine tokens (wall_lost, path_nodes, bias_flip, rvol5). v2 drops any segment that contains a token. Can Neutro publish a human why_text so no context is lost?
4. P&L: trades_closed.metrics aggregates by category across all tickers, so the app cannot show index-only stats from it. Should the app compute stats from closed[] rows (the _1c fields), or should the backend publish index-only metrics? Until then the real state is the empty state.
5. The snapshot has a real capture for SPY only. QQQ/IWM live and gamma screens are badged demo. Send real QQQ/IWM captures if the prototype should show them.
6. The Belief, Review, Learning, Shadows and Book fixtures are 11/19–12/08 publishes. The screens show each publish date honestly, but a fresh fixture set would make the review read truer.
7. The UOA scanner is off (status.enabled false) and its by_symbol list includes AMD (dropped). Confirm UOA stays a shadow-only page on iOS with no controls.
