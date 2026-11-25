# Factory MIS: Cash-Only Domain ERD

This ERD documents schema version 3 in `factory_mis_schema_v2.sql`. The historic filename is retained so existing references continue to work. Purchases, sales, and expenses are fully cash-settled at confirmation; there are no credit, debt, receivable, payable, installment, or refund workflows.

## Conventions

- Money is stored as integer minor units (two decimal places) in USD and AFN.
- Quantity is stored as integer grams; the interface presents kilograms.
- `rate_micro` is AFN per USD multiplied by 1,000,000.
- Business dates are stored as Gregorian `YYYY-MM-DD`; Persian calendar conversion belongs at the UI boundary.
- `settings.global_currency` is the reporting/default document currency. Each document stores its own pricing currency and a captured conversion rate.
- Every cash movement stores the actual physical currency and amount. For a purchase, sale, or expense it also stores the signed equivalent in that document's currency and, when currencies differ, the explicit rate used.
- Cash and stock movements are append-only. A confirmed transaction is corrected by linked reversal movements and a void status, never by deleting or overwriting its effects.
- `source_table` + `source_id` are polymorphic references and are not ordinary foreign keys. The schema validates them with triggers; the application must still use one database transaction per confirmation/void.

## Entity relationship diagram

```mermaid
erDiagram
  SETTINGS {
    int id PK "singleton"
    string factory_name
    string global_currency "USD or AFN"
    string calendar
    int default_low_stock_g
  }
  EXCHANGE_RATES {
    int id PK
    string effective_at
    int afn_per_usd_micro
  }
  SUPPLIERS {
    int id PK
    string name UK
    string phone
    string address
  }
  CUSTOMERS {
    int id PK
    string name UK
    string phone
    string address
  }
  ITEMS {
    int id PK
    string kind "raw or finished"
    string name
    int produces_item_id FK "required for raw"
    int low_stock_threshold_g
  }
  INVENTORY_BALANCES {
    int item_id PK, FK
    int qty_g
    int value_usd_minor
    int value_afn_minor
  }
  EXPENSE_CATEGORIES {
    int id PK
    string name UK
  }
  PURCHASES {
    int id PK
    string business_date
    int supplier_id FK "optional"
    string supplier_name
    int item_id FK "raw item"
    int qty_g
    int price_per_kg_minor
    string currency "document currency"
    int total_minor
    int rate_micro "captured rate"
    string status "draft, confirmed, voided"
  }
  PRODUCTIONS {
    int id PK
    string business_date
    int raw_item_id FK
    int product_item_id FK "must match raw mapping"
    int raw_qty_g
    int output_qty_g
    string status
  }
  SALES {
    int id PK
    string business_date
    int customer_id FK "optional"
    string customer_name
    int item_id FK "finished item"
    int qty_g
    int price_per_kg_minor
    string currency "document currency"
    int total_minor
    int rate_micro "captured rate"
    string status
  }
  EXPENSES {
    int id PK
    string business_date
    int category_id FK
    string description
    string currency "document currency"
    int total_minor
    int rate_micro "captured rate"
    string status
  }
  CURRENCY_EXCHANGES {
    int id PK
    string business_date
    string from_currency
    int from_amount_minor
    string to_currency
    int to_amount_minor
    int rate_micro
    string status
  }
  CASH_MOVEMENTS {
    int id PK
    string business_date
    string currency "actual physical currency"
    int amount_minor "signed actual amount"
    string movement_type
    string source_table
    int source_id
    int rate_micro "required when currencies differ"
    int txn_value_minor "signed document-currency equivalent"
    int reverses_id FK
  }
  CASH_BALANCES {
    string currency PK
    int balance_minor
  }
  STOCK_MOVEMENTS {
    int id PK
    string business_date
    int item_id FK
    string movement_type
    int qty_g "signed"
    int value_usd_minor
    int value_afn_minor
    string source_table
    int source_id
    int reverses_id FK
  }
  BACKUP_LOG {
    int id PK
    string created_at
    string kind
  }

  SUPPLIERS |o--o{ PURCHASES : "optional supplier"
  CUSTOMERS |o--o{ SALES : "optional customer"
  EXPENSE_CATEGORIES ||--o{ EXPENSES : "classifies"
  ITEMS ||--o{ PURCHASES : "raw material bought"
  ITEMS ||--o{ SALES : "finished product sold"
  ITEMS ||--o{ PRODUCTIONS : "raw input"
  ITEMS ||--o{ PRODUCTIONS : "finished output"
  ITEMS |o--o{ ITEMS : "raw maps to one finished item"
  ITEMS ||--|| INVENTORY_BALANCES : "current balance"
  ITEMS ||--o{ STOCK_MOVEMENTS : "stock ledger"
  PURCHASES ||..o{ CASH_MOVEMENTS : "cash paid"
  SALES ||..o{ CASH_MOVEMENTS : "cash received and change"
  EXPENSES ||..o{ CASH_MOVEMENTS : "cash paid"
  CURRENCY_EXCHANGES ||..|{ CASH_MOVEMENTS : "two currency legs"
  PURCHASES ||..o{ STOCK_MOVEMENTS : "adds raw stock"
  PRODUCTIONS ||..|{ STOCK_MOVEMENTS : "consumes and produces"
  SALES ||..o{ STOCK_MOVEMENTS : "removes finished stock"
  CASH_BALANCES ||--o{ CASH_MOVEMENTS : "cached sum"
  CASH_MOVEMENTS |o--o| CASH_MOVEMENTS : "reverses"
  STOCK_MOVEMENTS |o--o| STOCK_MOVEMENTS : "reverses"
```

## Lifecycle and relationship notes

- Operational documents begin as `draft`. Drafts can be edited or deleted. Confirmation requires all linked stock/cash effects and freezes document fields. A confirmed document can only become `voided` after every ledger effect has an exact reversal; voided documents are frozen.
- A purchase must reference a raw item; a sale must reference a finished item. Each raw item has one finished-product mapping, and a production record must use that exact mapping.
- Supplier/customer IDs are optional. The transaction's typed party name is retained even when a master record is selected.
- A cash-only deal can have several cash-movement rows to represent USD/AFN splits and, for sales, change. The sum of signed `txn_value_minor` rows must equal exactly `-total_minor` for purchases/expenses or `+total_minor` for sales.
- Currency exchange records have exactly two cash legs, one negative in the source currency and one positive in the destination currency. Exchange principal is not revenue or expense.
- Stock/cash confirmation and reversal operations must be wrapped in one SQLite transaction. Trigger failures (including insufficient stock/cash) must roll the entire operation back.
