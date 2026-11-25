# Factory MIS: Cash-Only Operation Flows

This document matches schema version 3 in `factory_mis_schema_v2.sql`. The historic filename is retained for existing references. The owner is the only operator. There are no credit, unpaid, installment, debt, refund, payroll, or arbitrary cash-income workflows.

## Money and quantity rules

1. The selected global currency (USD or AFN) is the default for new document prices and the currency used for consolidated reporting.
2. A document stores its own pricing currency and the AFN-per-USD rate captured when it is recorded. Changing the global currency never rewrites a historical document or rate.
3. USD and AFN are separate physical cash balances. Every cash line stores its actual currency and signed amount.
4. If a cash line's currency differs from the document currency, the owner must select or enter its explicit rate. Never infer a missing rate.
5. A cash line stores the rounded equivalent in document-currency minor units, using SQLite `ROUND` semantics (half away from zero). All signed equivalents must sum exactly to the document total (negative for an outgoing purchase/expense; positive net for a sale). Do not combine currencies before converting each line.
6. Values are stored in cents/pul (minor units); weights are stored as grams and displayed as kilograms. Convert/format at the interface boundary.

Every confirmation or void operation is one SQLite transaction. Write the draft's related ledger movements, change its status last, and roll back all writes if any validation or trigger fails.

## 1. Purchase

```mermaid
flowchart TD
  A["Create or edit draft"] --> B["Select or type supplier"]
  B --> C["Select raw material"]
  C --> D["Enter date, kg, unit price, document currency"]
  D --> E["Calculate total and payment allocation"]
  E --> F{"Different cash currency?"}
  F -- Yes --> G["Require explicit exchange rate"]
  F -- No --> H
  G --> H["Require exact total after conversion"]
  H --> I{"Enough cash in every currency?"}
  I -- No --> J["Show a Persian validation error"]
  I -- Yes --> K["BEGIN TRANSACTION"]
  K --> L["Insert draft purchase"]
  L --> M["Insert purchase stock movement with captured value"]
  M --> N["Insert one cash movement per actual currency"]
  N --> O["Confirm purchase; trigger checks full settlement and stock"]
  O --> P["COMMIT"]
  P --> Q["Raw stock increases; actual USD/AFN cash decreases"]
```

Supplier selection is optional; the typed supplier name is retained. The cash allocation is fully paid at confirmation. No later settlement is possible.

## 2. Production

```mermaid
flowchart TD
  A["Create or edit draft"] --> B["Select raw material"]
  B --> C["Show its mapped finished product"]
  C --> D["Enter raw input kg and finished output kg"]
  D --> E["Calculate loss = input - output"]
  E --> F{"Output <= input and raw stock sufficient?"}
  F -- No --> G["Show a Persian validation error"]
  F -- Yes --> H["BEGIN TRANSACTION"]
  H --> I["Insert draft production"]
  I --> J["Consume raw stock at weighted-average cost"]
  J --> K["Add finished stock at consumed cost"]
  K --> L["Confirm production"]
  L --> M["COMMIT; cash balances do not change"]
```

Input must be positive, output may be zero but cannot exceed input, and the product must match the raw material's configured mapping. Loss is recorded in grams in storage and displayed in kilograms.

## 3. Sale

```mermaid
flowchart TD
  A["Create or edit draft"] --> B["Select or type customer"]
  B --> C["Select finished product and check stock"]
  C --> D["Enter date, kg, unit price, document currency"]
  D --> E["Calculate total"]
  E --> F["Record received cash by actual currency"]
  F --> G{"Any received currency differs from document currency?"}
  G -- Yes --> H["Require explicit rate for that cash line"]
  G -- No --> I
  H --> I["Record change, if any, as a negative cash line"]
  I --> J{"Net document-currency equivalent equals total?"}
  J -- No --> K["Show a Persian validation error"]
  J -- Yes --> L["BEGIN TRANSACTION"]
  L --> M["Insert draft sale and stock-out movement"]
  M --> N["Insert received-cash and change movements"]
  N --> O["Confirm sale; trigger checks full receipt and stock"]
  O --> P["COMMIT"]
  P --> Q["Finished stock decreases; actual USD/AFN cash increases net"]
```

Customer selection is optional. Change is part of the original sale settlement, not a later refund. The sale must be fully settled in the same transaction. Record cost of goods sold only when inventory costing data is reliable.

## 4. Expense

```mermaid
flowchart TD
  A["Create or edit draft"] --> B["Choose permitted operating category"]
  B --> C["Enter date, description, amount and document currency"]
  C --> D["Allocate payment to USD, AFN, or both"]
  D --> E{"Different payment currency?"}
  E -- Yes --> F["Require explicit rate"]
  E -- No --> G
  F --> G["Require exact total after conversion"]
  G --> H{"Enough cash in every currency?"}
  H -- No --> I["Show a Persian validation error"]
  H -- Yes --> J["BEGIN TRANSACTION"]
  J --> K["Insert draft expense and cash-out movements"]
  K --> L["Confirm fully paid expense"]
  L --> M["COMMIT"]
```

Permitted categories are electricity, transportation, repairs and maintenance, factory rent, and other factory operating expenses. “Other” describes operating expenses only; it is not an arbitrary cash-expense category.

## 5. Currency exchange

```mermaid
flowchart TD
  A["Create draft exchange"] --> B["Choose source currency and amount"]
  B --> C["Enter AFN-per-USD rate"]
  C --> D["Calculate destination amount using documented rounding"]
  D --> E{"Enough source-currency cash?"}
  E -- No --> F["Show a Persian validation error"]
  E -- Yes --> G["BEGIN TRANSACTION"]
  G --> H["Insert exchange record"]
  H --> I["Insert source-currency outflow"]
  I --> J["Insert destination-currency inflow"]
  J --> K["Confirm exchange with exactly two legs"]
  K --> L["Confirmation appends the exchange rate to exchange_rates"]
  L --> M["COMMIT; principal is not revenue or expense"]
```

## 6. Confirmed transaction cancellation

```mermaid
flowchart TD
  A["Open confirmed transaction"] --> B["Enter cancellation reason"]
  B --> C["BEGIN TRANSACTION"]
  C --> D["Insert an exact opposite cash movement for each original cash row"]
  D --> E["Insert an exact opposite stock movement for each original stock row"]
  E --> F{"Would reversal make cash or stock negative?"}
  F -- Yes --> G["ROLLBACK and explain the blocker in Persian"]
  F -- No --> H["Mark original document voided"]
  H --> I["COMMIT; original and reversal remain in history"]
```

Drafts may be edited or deleted. Confirmed records cannot be edited or deleted; they can only be voided with complete, linked reversals and a reason. A voided record is frozen. Reversal is an audit correction, not a customer/supplier refund feature.

## Domain states and validation

- Valid document states: `draft -> confirmed -> voided`. No unpaid or partial states exist.
- Purchases, sales, and expenses cannot be confirmed unless the sum of converted cash allocations exactly equals the document amount.
- Purchases and sales also require their stock movement before confirmation. Production requires both raw consumption and finished output movement.
- Cash outflows cannot exceed the corresponding physical currency balance; sale receipts are inflows. Stock cannot become negative.
- Each raw material maps to one finished product, and production must follow that mapping.
- Store entered Persian names/descriptions as entered. Search normalization, if later added, must not modify the stored/displayed value.
- User-facing labels, errors, statuses, and help text are Persian. Persian/Jalali formatting and RTL behavior belong to the UI, not canonical stored values.
