# Prompt 09 — Implement Cash Management, Currency Exchange, and Expenses

## A. Cash management

The application has two physical cash accounts:
- USD cash.
- AFN cash.

Show the actual balance of each account separately. Also show a consolidated cash value in the selected global currency, with the exchange rate and valuation context used.

### Cash history
Record and display:
- Cash received from sales.
- Cash paid for purchases.
- Cash paid for operating expenses.
- Transfers resulting from currency exchange.
- Opening balances.
- Audited corrections or reversals.

Every cash movement must be traceable to its source transaction. Do not add a generic miscellaneous income or expense workflow.

### Currency exchange
Allow the owner to exchange USD for AFN or AFN for USD.

For each exchange, record:
- Date.
- Source currency and amount.
- Destination currency and amount.
- Agreed exchange rate.
- Optional fee, if there is an actual fee.

Example: USD 100 exchanged for AFN 7,000 at 70 AFN per USD.

After confirmation:
- Reduce the source cash account.
- Increase the destination cash account.
- Record the exchange in cash history.
- Do not count the exchanged principal as revenue or expense.
- If a real fee exists, record that fee as an operating expense with a clear description.

Prevent an exchange that would make the source cash balance negative.

### Cash integrity
- Calculate balances from opening balances and recorded movements, or use a safely maintained balance with reconciliation.
- Never allow outgoing payments to overdraw an account.
- Never combine USD and AFN without conversion.
- Preserve the actual currency and amount of every movement.
- Show a useful daily and historical cash movement view.

## B. Expenses

Allow the owner to record factory operating expenses in these categories:
- Electricity.
- Transportation.
- Repairs and maintenance.
- Factory rent.
- Other factory operating expenses.

Each expense includes:
- Date.
- Category.
- Description.
- Amount in the global/document currency.
- Payment in USD, AFN, or both.
- Explicit exchange rate for a payment currency that differs from the document currency.

Every expense must be fully paid at confirmation. Before confirming an outgoing payment, check the actual balance of each cash account used and prevent a negative balance.

After confirmation:
- Reduce the relevant cash account(s).
- Record the expense.
- Update expense history, cash history, dashboard, and reports.

Draft expenses can be edited. Confirmed expenses require an auditable reversal for cancellation.

## Persian UI
All screens, transaction types, descriptions, categories, filters, and confirmations must be Persian and RTL. The USD and AFN codes may remain Latin for clarity.

## Acceptance tests
Test both exchange directions, insufficient source cash, expense in each currency, mixed-currency expense, invalid rate, expense reversal, and cash-history consistency.
