# Prompt 08 — Implement Cash-Only Finished Product Sales

Implement the complete sales workflow.

## Sale form
The owner records:
- Sale date.
- Customer: select a registered customer or type a name.
- Finished product.
- Quantity sold in kg.
- Unit selling price in the global/document currency.
- Total sale amount.
- Received payment allocation in USD, AFN, or both.
- Explicit exchange rate for any payment currency different from the document currency.
- Optional description/reference if useful.

Show available finished-product stock while the owner enters the sale quantity.

## Payment behavior
- Every sale must be fully paid at confirmation.
- No credit sales, unpaid amounts, customer debt, or later collection.
- Allow receipt in USD, AFN, or a combination.
- Validate that the payment allocations equal the full sale amount after conversion and rounding.
- Do not check whether the cash account already has a sufficient balance for an incoming receipt. A sale is an inflow.
- Record each actual received amount in its correct physical currency account.
- Never silently assume an exchange rate.

## Confirmation effects
After confirmation:
- Decrease finished product inventory by the sold quantity.
- Increase the relevant USD and/or AFN cash balances.
- Record sales revenue.
- Record cost of goods sold when reliable inventory cost data is available.
- Update customer sales history, cash history, dashboard, and reports.

## Sales history
Provide:
- Search and date filters.
- Customer and product filters.
- Quantity, unit price, total, and received-currency breakdown.
- Detail view and receipt.
- Clear transaction status.

## Corrections
Draft sales can be edited. Confirmed sales must not be silently edited or deleted. Corrections must use an auditable reversal process that restores inventory and reverses the original cash/revenue effects.

## Persian UI
All visible copy, forms, receipts, validation, and status labels must be Persian and RTL. Use Persian date and number presentation consistently.

## Acceptance tests
Test full USD receipt, full AFN receipt, mixed receipt, insufficient finished stock, invalid payment allocation, exchange-rate handling, duplicate submission, and cancellation reversal.
