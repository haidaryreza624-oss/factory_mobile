# Prompt 10 — Complete Reports, Analytics, and Financial Consistency

Build useful reports from real persisted transactions. Do not create decorative charts with invented values.

## Reports

### Purchases
- Purchase totals by day, month, and selected period.
- Quantity purchased by raw material.
- Purchase cost and average price.
- Supplier purchase history.

### Production
- Raw material input.
- Finished product output.
- Production loss.
- Production totals by day, month, material, and product.

### Inventory
- Current raw material stock.
- Current finished product stock.
- Stock movement history.
- Low-stock items.
- Inventory valuation where reliable cost data exists.

### Sales
- Revenue by day, month, and selected period.
- Quantity sold by product.
- Average selling price.
- Customer sales history.

### Cash
- Actual USD cash balance.
- Actual AFN cash balance.
- Cash inflows and outflows by currency.
- Currency exchange history.
- Consolidated cash value in the global currency.

### Expenses
- Total expenses by period.
- Expenses by category.
- Actual payment currency breakdown.
- Global-currency equivalent.

### Profit and loss
Show, when reliable underlying data is available:
- Sales revenue.
- Cost of goods sold.
- Gross profit.
- Operating expenses.
- Net operating profit.

Clearly distinguish cash position from profit. Opening cash and currency exchange principal are not revenue. Purchases of raw materials are inventory acquisition, not automatically an operating expense at the time of purchase. Production moves inventory cost; sales recognize cost of goods sold.

## Filters and presentation
- Persian calendar date ranges.
- Daily, monthly, and yearly summaries where useful.
- Filters by product, raw material, supplier, customer, and expense category.
- Persian labels, number formatting, and RTL tables/charts.
- Clear units and currency labels.
- Export or print only if the existing application supports it; exported content must remain readable and correctly localized.

## Financial consistency checks
Verify that:
- USD and AFN are never added without conversion.
- Each payment allocation retains its actual cash currency, amount, and exchange rate.
- Historical exchange rates are not overwritten.
- Every cash movement is linked to a valid source.
- Purchases increase raw material stock.
- Production consumes raw material and creates finished product stock.
- Sales reduce finished product stock.
- Expenses reduce cash.
- Currency exchange moves cash between accounts without becoming revenue or expense.
- Opening balances are not misclassified as operating activity.
- Reports reconcile with transaction histories.

## Acceptance tests
Use realistic scenarios spanning multiple dates and both currencies. Compare report totals against the underlying transactions and cash balances. Fix discrepancies rather than hiding them in the UI.
