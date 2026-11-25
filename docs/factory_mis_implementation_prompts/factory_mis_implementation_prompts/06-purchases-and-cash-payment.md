# Prompt 06 — Implement Cash-Only Raw Material Purchases

Build the full purchase workflow using the existing domain model.

## Purchase form
The owner records:
- Purchase date.
- Supplier: select a registered supplier or type a name.
- Raw material.
- Quantity in kg.
- Unit purchase price in the global/document currency.
- Total purchase amount.
- Payment allocation: USD, AFN, or both.
- Exchange rate for each allocation when its currency differs from the document currency.
- Optional description/reference if useful.

Calculate totals automatically and show the owner a clear payment breakdown.

## Payment behavior
A purchase must be paid in full at confirmation. There is no credit, debt, unpaid balance, or later settlement.

Allow mixed payment. For example, a purchase priced at AFN 50,000 may be paid partly in AFN and partly in USD, using an explicit exchange rate for the USD portion.

Before confirming an outgoing payment:
- Check that each selected cash account has sufficient actual balance.
- Do not allow any cash account to become negative.
- Confirm that the payment allocations equal the full purchase amount after conversion and rounding.
- Never invent or silently apply an exchange rate.

## After confirmation
- Add the purchased quantity to raw material inventory.
- Decrease the relevant physical USD and/or AFN cash balances.
- Record the purchase and its payment allocations.
- Make it visible in purchase history, cash history, inventory movements, dashboard, and reports.

## Purchase history
Provide:
- Search and date filters.
- Supplier and raw material filters.
- Quantity, unit price, total, and payment currency breakdown.
- A detailed transaction view.
- A printable or shareable purchase receipt if the existing app supports it.

## Editing and cancellation
- Draft purchases can be edited.
- Confirmed purchases must not be silently edited or hard-deleted.
- Cancellation must create an auditable reversal of the inventory and cash effects.

## Persian UI
All forms, labels, status text, errors, confirmations, and receipts must be Persian and RTL. Display kg and currencies clearly.

## Acceptance tests
Test full USD payment, full AFN payment, mixed payment, insufficient cash, invalid exchange rate, rounding, duplicate submission, and cancellation reversal.
