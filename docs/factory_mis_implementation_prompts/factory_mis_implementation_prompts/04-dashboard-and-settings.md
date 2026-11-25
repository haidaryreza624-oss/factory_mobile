# Prompt 04 — Implement the Dashboard and Application Settings

Implement these features using the existing architecture and the established Persian design system.

## A. Dashboard

The dashboard is the owner's daily overview, not a collection of decorative cards.

### Financial overview
Show:
- Total cash value converted into the selected global currency.
- Actual USD cash balance.
- Actual AFN cash balance.
- Sales for today and the selected month.
- Purchases for today and the selected month.
- Operating expenses for today and the selected month.
- Gross profit and net operating profit for a clearly identified period.

For converted totals, show the exchange-rate context or valuation date. Never add USD and AFN without conversion.

### Operational overview
Show:
- Available raw material stock in kg.
- Available finished product stock in kg.
- Today's production input and output.
- Today's production loss.
- Today's sold quantity.
- Low-stock warnings.

### Recent activity
Provide a useful, compact activity list for recent purchases, production records, sales, expenses, and currency exchanges. Each item should lead to its detail view.

### Dashboard behavior
- Use real persisted data, not hardcoded sample metrics.
- Handle the first-run/empty state gracefully.
- Provide date-period context for metrics.
- Make the most important operational warnings easy to notice.
- Avoid showing misleading profit values when required cost data is unavailable.

## B. Settings

Provide a clear settings area for:
- Global currency selection: USD or AFN.
- Current exchange rates between USD and AFN.
- Preferred date/number display behavior if the existing product supports it.
- Low-stock thresholds or alert preferences if supported.
- Basic factory information if needed.

### Global currency behavior
Changing global currency must not silently rewrite historical transactions or exchange rates. Explain the effect before the change. Preserve historical document currency and rates. Use a controlled period transition or explicit migration behavior if the existing accounting model requires it.

## Acceptance criteria
- Dashboard values are calculated from actual application data.
- USD and AFN cash balances are always shown separately.
- Consolidated cash value uses a known exchange rate.
- Empty and error states are polished and Persian.
- Settings changes persist and are reflected consistently across the app.
