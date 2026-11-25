-- =====================================================================
-- Factory MIS - SQLite schema v3 (cash-only domain)
-- ---------------------------------------------------------------------
-- Purchases, sales, and expenses are drafts until confirmed with full
-- cash settlement. Credit, installments, debt, and refunds are not part
-- of this product.
--
-- CONVENTIONS
--   * Money   : INTEGER minor units (x100) for BOTH currencies.
--   * Weight  : INTEGER grams.
--   * Rates   : INTEGER "AFN per 1 USD" x 1,000,000 (rate_micro).
--   * Dates   : business_date = local Gregorian 'YYYY-MM-DD'; occurred_at = UTC ISO.
--   * Cash and stock are APPEND-ONLY ledgers; mistakes are VOIDED with
--     reversal rows. A cash movement stores the actual currency/amount,
--     its document-currency equivalent, and its rate when currencies differ.
--
-- RUN PER CONNECTION:  PRAGMA foreign_keys = ON;
-- Needs SQLite >= 3.8.3 (CTE views).
--
-- CONFIRM: insert all required cash/stock movements, then change the
-- document from draft to confirmed in ONE transaction. Triggers validate
-- full settlement and the expected stock effect.
-- VOID: insert exact reversal rows, then mark the document voided in the
-- same transaction. Negative-cash/stock checks may block the reversal.
-- =====================================================================

PRAGMA foreign_keys = ON;

-- ---------------------------------------------------------------------
-- 1. SETTINGS (single row)
-- ---------------------------------------------------------------------
CREATE TABLE settings (
  id                  INTEGER PRIMARY KEY CHECK (id = 1),
  factory_name        TEXT    NOT NULL DEFAULT '',
  global_currency     TEXT    NOT NULL DEFAULT 'AFN' CHECK (global_currency IN ('USD','AFN')),
  calendar            TEXT    NOT NULL DEFAULT 'gregorian' CHECK (calendar IN ('gregorian','solar_hijri')),
  default_low_stock_g INTEGER NOT NULL DEFAULT 0 CHECK (default_low_stock_g >= 0),
  setup_completed     INTEGER NOT NULL DEFAULT 0 CHECK (setup_completed IN (0,1)),
  created_at          TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now'))
);
INSERT INTO settings (id) VALUES (1);

CREATE TABLE exchange_rates (
  id                INTEGER PRIMARY KEY,
  effective_at      TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now')),
  afn_per_usd_micro INTEGER NOT NULL CHECK (afn_per_usd_micro > 0),
  note              TEXT
);
CREATE INDEX idx_rates_effective ON exchange_rates (effective_at DESC, id DESC);
CREATE TRIGGER trg_exchange_rates_immutable_update BEFORE UPDATE ON exchange_rates
BEGIN SELECT RAISE(ABORT,'نرخ ثبت‌شده قابل ویرایش نیست؛ نرخ جدید ثبت کنید'); END;
CREATE TRIGGER trg_exchange_rates_immutable_delete BEFORE DELETE ON exchange_rates
BEGIN SELECT RAISE(ABORT,'حذف نرخ ثبت‌شده مجاز نیست'); END;

-- ---------------------------------------------------------------------
-- 2. BASIC INFORMATION
-- ---------------------------------------------------------------------
CREATE TABLE suppliers (
  id         INTEGER PRIMARY KEY,
  name       TEXT NOT NULL COLLATE NOCASE UNIQUE,
  phone      TEXT,
  address    TEXT,
  notes      TEXT,
  is_active  INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now')),
  CHECK (length(trim(name)) > 0)
);

CREATE TABLE customers (
  id         INTEGER PRIMARY KEY,
  name       TEXT NOT NULL COLLATE NOCASE UNIQUE,
  phone      TEXT,
  address    TEXT,
  notes      TEXT,
  is_active  INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now')),
  CHECK (length(trim(name)) > 0)
);

CREATE TABLE items (
  id                    INTEGER PRIMARY KEY,
  kind                  TEXT    NOT NULL CHECK (kind IN ('raw','finished')),
  name                  TEXT    NOT NULL COLLATE NOCASE,
  produces_item_id      INTEGER REFERENCES items(id) ON DELETE RESTRICT,
  low_stock_threshold_g INTEGER CHECK (low_stock_threshold_g IS NULL OR low_stock_threshold_g >= 0),
  is_active             INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
  notes                 TEXT,
  created_at            TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now')),
  UNIQUE (kind, name),
  CHECK (length(trim(name)) > 0),
  CHECK ( (kind = 'raw'      AND produces_item_id IS NOT NULL)
       OR (kind = 'finished' AND produces_item_id IS NULL) )
);

CREATE TRIGGER trg_items_link_ins BEFORE INSERT ON items
WHEN NEW.kind = 'raw'
 AND (SELECT kind FROM items WHERE id = NEW.produces_item_id) IS NOT 'finished'
BEGIN SELECT RAISE(ABORT, 'ماده خام باید به یک محصول نهایی مرتبط باشد'); END;

CREATE TRIGGER trg_items_link_upd BEFORE UPDATE ON items
WHEN NEW.kind = 'raw'
 AND (SELECT kind FROM items WHERE id = NEW.produces_item_id) IS NOT 'finished'
BEGIN SELECT RAISE(ABORT, 'ماده خام باید به یک محصول نهایی مرتبط باشد'); END;

CREATE TABLE inventory_balances (
  item_id         INTEGER PRIMARY KEY REFERENCES items(id) ON DELETE RESTRICT,
  qty_g           INTEGER NOT NULL DEFAULT 0 CHECK (qty_g >= 0),
  value_usd_minor INTEGER NOT NULL DEFAULT 0,
  value_afn_minor INTEGER NOT NULL DEFAULT 0
);

CREATE TRIGGER trg_items_balance_row AFTER INSERT ON items
BEGIN INSERT INTO inventory_balances (item_id) VALUES (NEW.id); END;

CREATE TABLE expense_categories (
  id        INTEGER PRIMARY KEY,
  name      TEXT NOT NULL COLLATE NOCASE UNIQUE,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
  CHECK (length(trim(name)) > 0)
);
INSERT INTO expense_categories (name) VALUES
  ('برق'), ('حمل‌ونقل'), ('تعمیر و نگهداری'), ('اجاره کارخانه'), ('سایر هزینه‌های عملیاتی');

-- ---------------------------------------------------------------------
-- 3. TRANSACTION HEADERS
--    currency / total_minor = the document's pricing currency and amount.
--    rate_micro = the document's captured AFN-per-USD valuation rate.
--    Actual settlement currency/amounts are recorded in cash_movements.
--    Documents are edited while draft; confirmation is immutable.
-- ---------------------------------------------------------------------
CREATE TABLE purchases (
  id                 INTEGER PRIMARY KEY,
  business_date      TEXT    NOT NULL CHECK (business_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  occurred_at        TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now')),
  supplier_id        INTEGER REFERENCES suppliers(id) ON DELETE RESTRICT,
  supplier_name      TEXT    NOT NULL,
  item_id            INTEGER NOT NULL REFERENCES items(id) ON DELETE RESTRICT,
  qty_g              INTEGER NOT NULL CHECK (qty_g > 0),
  price_per_kg_minor INTEGER NOT NULL CHECK (price_per_kg_minor >= 0),
  currency           TEXT    NOT NULL CHECK (currency IN ('USD','AFN')),
  total_minor        INTEGER NOT NULL CHECK (total_minor >= 0),
  rate_micro         INTEGER NOT NULL CHECK (rate_micro > 0),
  status             TEXT    NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','confirmed','voided')),
  voided_at          TEXT,
  void_reason        TEXT,
  notes              TEXT,
  CHECK (length(trim(supplier_name)) > 0),
  CHECK (total_minor = CAST(ROUND(1.0 * qty_g * price_per_kg_minor / 1000) AS INTEGER)),
  CHECK (status <> 'voided' OR (void_reason IS NOT NULL AND length(trim(void_reason)) > 0)),
  CHECK ((status = 'voided') = (voided_at IS NOT NULL))
);

CREATE TABLE productions (
  id              INTEGER PRIMARY KEY,
  business_date   TEXT    NOT NULL CHECK (business_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  occurred_at     TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now')),
  raw_item_id     INTEGER NOT NULL REFERENCES items(id) ON DELETE RESTRICT,
  product_item_id INTEGER NOT NULL REFERENCES items(id) ON DELETE RESTRICT,
  raw_qty_g       INTEGER NOT NULL CHECK (raw_qty_g > 0),
  output_qty_g    INTEGER NOT NULL CHECK (output_qty_g >= 0),
  status          TEXT    NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','confirmed','voided')),
  voided_at       TEXT,
  void_reason     TEXT,
  notes           TEXT,
  CHECK (output_qty_g <= raw_qty_g),
  CHECK (status <> 'voided' OR (void_reason IS NOT NULL AND length(trim(void_reason)) > 0)),
  CHECK ((status = 'voided') = (voided_at IS NOT NULL))
);

CREATE TABLE sales (
  id                 INTEGER PRIMARY KEY,
  business_date      TEXT    NOT NULL CHECK (business_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  occurred_at        TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now')),
  customer_id        INTEGER REFERENCES customers(id) ON DELETE RESTRICT,
  customer_name      TEXT    NOT NULL,
  item_id            INTEGER NOT NULL REFERENCES items(id) ON DELETE RESTRICT,
  qty_g              INTEGER NOT NULL CHECK (qty_g > 0),
  price_per_kg_minor INTEGER NOT NULL CHECK (price_per_kg_minor >= 0),
  currency           TEXT    NOT NULL CHECK (currency IN ('USD','AFN')),
  total_minor        INTEGER NOT NULL CHECK (total_minor >= 0),
  rate_micro         INTEGER NOT NULL CHECK (rate_micro > 0),
  status             TEXT    NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','confirmed','voided')),
  voided_at          TEXT,
  void_reason        TEXT,
  notes              TEXT,
  CHECK (length(trim(customer_name)) > 0),
  CHECK (total_minor = CAST(ROUND(1.0 * qty_g * price_per_kg_minor / 1000) AS INTEGER)),
  CHECK (status <> 'voided' OR (void_reason IS NOT NULL AND length(trim(void_reason)) > 0)),
  CHECK ((status = 'voided') = (voided_at IS NOT NULL))
);

CREATE TABLE expenses (
  id            INTEGER PRIMARY KEY,
  business_date TEXT    NOT NULL CHECK (business_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  occurred_at   TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now')),
  category_id   INTEGER NOT NULL REFERENCES expense_categories(id) ON DELETE RESTRICT,
  description   TEXT    NOT NULL DEFAULT '',
  currency      TEXT    NOT NULL CHECK (currency IN ('USD','AFN')),
  total_minor   INTEGER NOT NULL CHECK (total_minor > 0),
  rate_micro    INTEGER NOT NULL CHECK (rate_micro > 0),
  status        TEXT    NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','confirmed','voided')),
  voided_at     TEXT,
  void_reason   TEXT,
  CHECK (status <> 'voided' OR (void_reason IS NOT NULL AND length(trim(void_reason)) > 0)),
  CHECK ((status = 'voided') = (voided_at IS NOT NULL))
);

CREATE TABLE currency_exchanges (
  id                INTEGER PRIMARY KEY,
  business_date     TEXT    NOT NULL CHECK (business_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  occurred_at       TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now')),
  from_currency     TEXT    NOT NULL CHECK (from_currency IN ('USD','AFN')),
  from_amount_minor INTEGER NOT NULL CHECK (from_amount_minor > 0),
  to_currency       TEXT    NOT NULL CHECK (to_currency IN ('USD','AFN')),
  to_amount_minor   INTEGER NOT NULL CHECK (to_amount_minor > 0),
  rate_micro        INTEGER NOT NULL CHECK (rate_micro > 0),
  status            TEXT    NOT NULL DEFAULT 'draft' CHECK (status IN ('draft','confirmed','voided')),
  voided_at         TEXT,
  void_reason       TEXT,
  notes             TEXT,
  CHECK (from_currency <> to_currency),
  CHECK (to_amount_minor = CASE from_currency
    WHEN 'USD' THEN CAST(ROUND(1.0 * from_amount_minor * rate_micro / 1000000) AS INTEGER)
    ELSE CAST(ROUND(1.0 * from_amount_minor * 1000000 / rate_micro) AS INTEGER)
  END),
  CHECK (status <> 'voided' OR (void_reason IS NOT NULL AND length(trim(void_reason)) > 0)),
  CHECK ((status = 'voided') = (voided_at IS NOT NULL))
);

-- Drafts can be edited or deleted. Confirmed and voided documents are frozen;
-- a confirmed document may only transition to voided after reversing its ledgers.
CREATE TRIGGER trg_purchases_insert_draft BEFORE INSERT ON purchases
WHEN NEW.status <> 'draft'
BEGIN SELECT RAISE(ABORT,'خرید جدید باید ابتدا به‌صورت پیش‌نویس ثبت شود'); END;
CREATE TRIGGER trg_sales_insert_draft BEFORE INSERT ON sales
WHEN NEW.status <> 'draft'
BEGIN SELECT RAISE(ABORT,'فروش جدید باید ابتدا به‌صورت پیش‌نویس ثبت شود'); END;
CREATE TRIGGER trg_productions_insert_draft BEFORE INSERT ON productions
WHEN NEW.status <> 'draft'
BEGIN SELECT RAISE(ABORT,'تولید جدید باید ابتدا به‌صورت پیش‌نویس ثبت شود'); END;
CREATE TRIGGER trg_expenses_insert_draft BEFORE INSERT ON expenses
WHEN NEW.status <> 'draft'
BEGIN SELECT RAISE(ABORT,'هزینه جدید باید ابتدا به‌صورت پیش‌نویس ثبت شود'); END;
CREATE TRIGGER trg_exchanges_insert_draft BEFORE INSERT ON currency_exchanges
WHEN NEW.status <> 'draft'
BEGIN SELECT RAISE(ABORT,'تبدیل ارز جدید باید ابتدا به‌صورت پیش‌نویس ثبت شود'); END;

CREATE TRIGGER trg_purchases_status BEFORE UPDATE OF status ON purchases
WHEN NOT ((OLD.status = 'draft' AND NEW.status = 'confirmed')
       OR (OLD.status = 'confirmed' AND NEW.status = 'voided')
       OR (OLD.status = 'draft' AND NEW.status = 'draft'))
BEGIN SELECT RAISE(ABORT,'تغییر وضعیت خرید مجاز نیست'); END;
CREATE TRIGGER trg_sales_status BEFORE UPDATE OF status ON sales
WHEN NOT ((OLD.status = 'draft' AND NEW.status = 'confirmed')
       OR (OLD.status = 'confirmed' AND NEW.status = 'voided')
       OR (OLD.status = 'draft' AND NEW.status = 'draft'))
BEGIN SELECT RAISE(ABORT,'تغییر وضعیت فروش مجاز نیست'); END;
CREATE TRIGGER trg_productions_status BEFORE UPDATE OF status ON productions
WHEN NOT ((OLD.status = 'draft' AND NEW.status = 'confirmed')
       OR (OLD.status = 'confirmed' AND NEW.status = 'voided')
       OR (OLD.status = 'draft' AND NEW.status = 'draft'))
BEGIN SELECT RAISE(ABORT,'تغییر وضعیت تولید مجاز نیست'); END;
CREATE TRIGGER trg_expenses_status BEFORE UPDATE OF status ON expenses
WHEN NOT ((OLD.status = 'draft' AND NEW.status = 'confirmed')
       OR (OLD.status = 'confirmed' AND NEW.status = 'voided')
       OR (OLD.status = 'draft' AND NEW.status = 'draft'))
BEGIN SELECT RAISE(ABORT,'تغییر وضعیت هزینه مجاز نیست'); END;
CREATE TRIGGER trg_exchanges_status BEFORE UPDATE OF status ON currency_exchanges
WHEN NOT ((OLD.status = 'draft' AND NEW.status = 'confirmed')
       OR (OLD.status = 'confirmed' AND NEW.status = 'voided')
       OR (OLD.status = 'draft' AND NEW.status = 'draft'))
BEGIN SELECT RAISE(ABORT,'تغییر وضعیت تبدیل ارز مجاز نیست'); END;

CREATE TRIGGER trg_purchases_confirm_unchanged BEFORE UPDATE OF status ON purchases
WHEN OLD.status='draft' AND NEW.status='confirmed' AND (
  NEW.business_date IS NOT OLD.business_date OR NEW.occurred_at IS NOT OLD.occurred_at
  OR NEW.supplier_id IS NOT OLD.supplier_id OR NEW.supplier_name IS NOT OLD.supplier_name
  OR NEW.item_id IS NOT OLD.item_id OR NEW.qty_g IS NOT OLD.qty_g
  OR NEW.price_per_kg_minor IS NOT OLD.price_per_kg_minor OR NEW.currency IS NOT OLD.currency
  OR NEW.total_minor IS NOT OLD.total_minor OR NEW.rate_micro IS NOT OLD.rate_micro
  OR NEW.void_reason IS NOT OLD.void_reason OR NEW.notes IS NOT OLD.notes
)
BEGIN SELECT RAISE(ABORT,'پیش از تأیید خرید، ابتدا پیش‌نویس را ذخیره کنید'); END;
CREATE TRIGGER trg_sales_confirm_unchanged BEFORE UPDATE OF status ON sales
WHEN OLD.status='draft' AND NEW.status='confirmed' AND (
  NEW.business_date IS NOT OLD.business_date OR NEW.occurred_at IS NOT OLD.occurred_at
  OR NEW.customer_id IS NOT OLD.customer_id OR NEW.customer_name IS NOT OLD.customer_name
  OR NEW.item_id IS NOT OLD.item_id OR NEW.qty_g IS NOT OLD.qty_g
  OR NEW.price_per_kg_minor IS NOT OLD.price_per_kg_minor OR NEW.currency IS NOT OLD.currency
  OR NEW.total_minor IS NOT OLD.total_minor OR NEW.rate_micro IS NOT OLD.rate_micro
  OR NEW.void_reason IS NOT OLD.void_reason OR NEW.notes IS NOT OLD.notes
)
BEGIN SELECT RAISE(ABORT,'پیش از تأیید فروش، ابتدا پیش‌نویس را ذخیره کنید'); END;
CREATE TRIGGER trg_productions_confirm_unchanged BEFORE UPDATE OF status ON productions
WHEN OLD.status='draft' AND NEW.status='confirmed' AND (
  NEW.business_date IS NOT OLD.business_date OR NEW.occurred_at IS NOT OLD.occurred_at
  OR NEW.raw_item_id IS NOT OLD.raw_item_id OR NEW.product_item_id IS NOT OLD.product_item_id
  OR NEW.raw_qty_g IS NOT OLD.raw_qty_g OR NEW.output_qty_g IS NOT OLD.output_qty_g
  OR NEW.void_reason IS NOT OLD.void_reason OR NEW.notes IS NOT OLD.notes
)
BEGIN SELECT RAISE(ABORT,'پیش از تأیید تولید، ابتدا پیش‌نویس را ذخیره کنید'); END;
CREATE TRIGGER trg_expenses_confirm_unchanged BEFORE UPDATE OF status ON expenses
WHEN OLD.status='draft' AND NEW.status='confirmed' AND (
  NEW.business_date IS NOT OLD.business_date OR NEW.occurred_at IS NOT OLD.occurred_at
  OR NEW.category_id IS NOT OLD.category_id OR NEW.description IS NOT OLD.description
  OR NEW.currency IS NOT OLD.currency OR NEW.total_minor IS NOT OLD.total_minor
  OR NEW.rate_micro IS NOT OLD.rate_micro OR NEW.void_reason IS NOT OLD.void_reason
)
BEGIN SELECT RAISE(ABORT,'پیش از تأیید هزینه، ابتدا پیش‌نویس را ذخیره کنید'); END;
CREATE TRIGGER trg_exchanges_confirm_unchanged BEFORE UPDATE OF status ON currency_exchanges
WHEN OLD.status='draft' AND NEW.status='confirmed' AND (
  NEW.business_date IS NOT OLD.business_date OR NEW.occurred_at IS NOT OLD.occurred_at
  OR NEW.from_currency IS NOT OLD.from_currency OR NEW.from_amount_minor IS NOT OLD.from_amount_minor
  OR NEW.to_currency IS NOT OLD.to_currency OR NEW.to_amount_minor IS NOT OLD.to_amount_minor
  OR NEW.rate_micro IS NOT OLD.rate_micro OR NEW.void_reason IS NOT OLD.void_reason
  OR NEW.notes IS NOT OLD.notes
)
BEGIN SELECT RAISE(ABORT,'پیش از تأیید تبدیل ارز، ابتدا پیش‌نویس را ذخیره کنید'); END;

CREATE TRIGGER trg_purchase_draft_ledger_lock BEFORE UPDATE ON purchases
WHEN OLD.status='draft' AND NEW.status='draft' AND (
  EXISTS (SELECT 1 FROM cash_movements WHERE source_table='purchases' AND source_id=OLD.id)
  OR EXISTS (SELECT 1 FROM stock_movements WHERE source_table='purchases' AND source_id=OLD.id)
)
BEGIN SELECT RAISE(ABORT,'پیش‌نویس دارای گردش آزمایشی قابل ویرایش نیست'); END;
CREATE TRIGGER trg_sale_draft_ledger_lock BEFORE UPDATE ON sales
WHEN OLD.status='draft' AND NEW.status='draft' AND (
  EXISTS (SELECT 1 FROM cash_movements WHERE source_table='sales' AND source_id=OLD.id)
  OR EXISTS (SELECT 1 FROM stock_movements WHERE source_table='sales' AND source_id=OLD.id)
)
BEGIN SELECT RAISE(ABORT,'پیش‌نویس دارای گردش آزمایشی قابل ویرایش نیست'); END;
CREATE TRIGGER trg_production_draft_ledger_lock BEFORE UPDATE ON productions
WHEN OLD.status='draft' AND NEW.status='draft'
 AND EXISTS (SELECT 1 FROM stock_movements WHERE source_table='productions' AND source_id=OLD.id)
BEGIN SELECT RAISE(ABORT,'پیش‌نویس دارای گردش آزمایشی قابل ویرایش نیست'); END;
CREATE TRIGGER trg_expense_draft_ledger_lock BEFORE UPDATE ON expenses
WHEN OLD.status='draft' AND NEW.status='draft'
 AND EXISTS (SELECT 1 FROM cash_movements WHERE source_table='expenses' AND source_id=OLD.id)
BEGIN SELECT RAISE(ABORT,'پیش‌نویس دارای گردش آزمایشی قابل ویرایش نیست'); END;
CREATE TRIGGER trg_exchange_draft_ledger_lock BEFORE UPDATE ON currency_exchanges
WHEN OLD.status='draft' AND NEW.status='draft'
 AND EXISTS (SELECT 1 FROM cash_movements WHERE source_table='currency_exchanges' AND source_id=OLD.id)
BEGIN SELECT RAISE(ABORT,'پیش‌نویس دارای گردش آزمایشی قابل ویرایش نیست'); END;

CREATE TRIGGER trg_purchases_no_delete BEFORE DELETE ON purchases
WHEN OLD.status <> 'draft'
  OR EXISTS (SELECT 1 FROM cash_movements WHERE source_table='purchases' AND source_id=OLD.id)
  OR EXISTS (SELECT 1 FROM stock_movements WHERE source_table='purchases' AND source_id=OLD.id)
BEGIN SELECT RAISE(ABORT,'حذف خرید تأییدشده مجاز نیست'); END;
CREATE TRIGGER trg_sales_no_delete BEFORE DELETE ON sales
WHEN OLD.status <> 'draft'
  OR EXISTS (SELECT 1 FROM cash_movements WHERE source_table='sales' AND source_id=OLD.id)
  OR EXISTS (SELECT 1 FROM stock_movements WHERE source_table='sales' AND source_id=OLD.id)
BEGIN SELECT RAISE(ABORT,'حذف فروش تأییدشده مجاز نیست'); END;
CREATE TRIGGER trg_productions_no_delete BEFORE DELETE ON productions
WHEN OLD.status <> 'draft'
  OR EXISTS (SELECT 1 FROM stock_movements WHERE source_table='productions' AND source_id=OLD.id)
BEGIN SELECT RAISE(ABORT,'حذف تولید تأییدشده مجاز نیست'); END;
CREATE TRIGGER trg_expenses_no_delete BEFORE DELETE ON expenses
WHEN OLD.status <> 'draft'
  OR EXISTS (SELECT 1 FROM cash_movements WHERE source_table='expenses' AND source_id=OLD.id)
BEGIN SELECT RAISE(ABORT,'حذف هزینه تأییدشده مجاز نیست'); END;
CREATE TRIGGER trg_exchanges_no_delete BEFORE DELETE ON currency_exchanges
WHEN OLD.status <> 'draft'
  OR EXISTS (SELECT 1 FROM cash_movements WHERE source_table='currency_exchanges' AND source_id=OLD.id)
BEGIN SELECT RAISE(ABORT,'حذف تبدیل ارز تأییدشده مجاز نیست'); END;

CREATE TRIGGER trg_purchases_frozen BEFORE UPDATE ON purchases
WHEN OLD.status <> 'draft' AND (
  OLD.status = 'voided' OR NEW.status <> 'voided'
  OR NEW.business_date IS NOT OLD.business_date OR NEW.occurred_at IS NOT OLD.occurred_at
  OR NEW.supplier_id IS NOT OLD.supplier_id OR NEW.supplier_name IS NOT OLD.supplier_name
  OR NEW.item_id IS NOT OLD.item_id OR NEW.qty_g IS NOT OLD.qty_g
  OR NEW.price_per_kg_minor IS NOT OLD.price_per_kg_minor OR NEW.currency IS NOT OLD.currency
  OR NEW.total_minor IS NOT OLD.total_minor OR NEW.rate_micro IS NOT OLD.rate_micro
  OR NEW.notes IS NOT OLD.notes
)
BEGIN SELECT RAISE(ABORT,'خرید تأییدشده قابل ویرایش نیست؛ آن را با ثبت دلیل لغو کنید'); END;
CREATE TRIGGER trg_sales_frozen BEFORE UPDATE ON sales
WHEN OLD.status <> 'draft' AND (
  OLD.status = 'voided' OR NEW.status <> 'voided'
  OR NEW.business_date IS NOT OLD.business_date OR NEW.occurred_at IS NOT OLD.occurred_at
  OR NEW.customer_id IS NOT OLD.customer_id OR NEW.customer_name IS NOT OLD.customer_name
  OR NEW.item_id IS NOT OLD.item_id OR NEW.qty_g IS NOT OLD.qty_g
  OR NEW.price_per_kg_minor IS NOT OLD.price_per_kg_minor OR NEW.currency IS NOT OLD.currency
  OR NEW.total_minor IS NOT OLD.total_minor OR NEW.rate_micro IS NOT OLD.rate_micro
  OR NEW.notes IS NOT OLD.notes
)
BEGIN SELECT RAISE(ABORT,'فروش تأییدشده قابل ویرایش نیست؛ آن را با ثبت دلیل لغو کنید'); END;
CREATE TRIGGER trg_productions_frozen BEFORE UPDATE ON productions
WHEN OLD.status <> 'draft' AND (
  OLD.status = 'voided' OR NEW.status <> 'voided'
  OR NEW.business_date IS NOT OLD.business_date OR NEW.occurred_at IS NOT OLD.occurred_at
  OR NEW.raw_item_id IS NOT OLD.raw_item_id OR NEW.product_item_id IS NOT OLD.product_item_id
  OR NEW.raw_qty_g IS NOT OLD.raw_qty_g OR NEW.output_qty_g IS NOT OLD.output_qty_g
  OR NEW.notes IS NOT OLD.notes
)
BEGIN SELECT RAISE(ABORT,'تولید تأییدشده قابل ویرایش نیست؛ آن را با ثبت دلیل لغو کنید'); END;
CREATE TRIGGER trg_expenses_frozen BEFORE UPDATE ON expenses
WHEN OLD.status <> 'draft' AND (
  OLD.status = 'voided' OR NEW.status <> 'voided'
  OR NEW.business_date IS NOT OLD.business_date OR NEW.occurred_at IS NOT OLD.occurred_at
  OR NEW.category_id IS NOT OLD.category_id OR NEW.description IS NOT OLD.description
  OR NEW.currency IS NOT OLD.currency OR NEW.total_minor IS NOT OLD.total_minor
  OR NEW.rate_micro IS NOT OLD.rate_micro
)
BEGIN SELECT RAISE(ABORT,'هزینه تأییدشده قابل ویرایش نیست؛ آن را با ثبت دلیل لغو کنید'); END;
CREATE TRIGGER trg_exchanges_frozen BEFORE UPDATE ON currency_exchanges
WHEN OLD.status <> 'draft' AND (
  OLD.status = 'voided' OR NEW.status <> 'voided'
  OR NEW.business_date IS NOT OLD.business_date OR NEW.occurred_at IS NOT OLD.occurred_at
  OR NEW.from_currency IS NOT OLD.from_currency OR NEW.from_amount_minor IS NOT OLD.from_amount_minor
  OR NEW.to_currency IS NOT OLD.to_currency OR NEW.to_amount_minor IS NOT OLD.to_amount_minor
  OR NEW.rate_micro IS NOT OLD.rate_micro OR NEW.notes IS NOT OLD.notes
)
BEGIN SELECT RAISE(ABORT,'تبدیل ارز تأییدشده قابل ویرایش نیست؛ آن را با ثبت دلیل لغو کنید'); END;

-- Item-kind sanity checks
CREATE TRIGGER trg_purchases_item_kind BEFORE INSERT ON purchases
WHEN (SELECT kind FROM items WHERE id = NEW.item_id) IS NOT 'raw'
BEGIN SELECT RAISE(ABORT,'خرید باید برای یک ماده خام ثبت شود'); END;

CREATE TRIGGER trg_sales_item_kind BEFORE INSERT ON sales
WHEN (SELECT kind FROM items WHERE id = NEW.item_id) IS NOT 'finished'
BEGIN SELECT RAISE(ABORT,'فروش باید برای یک محصول نهایی ثبت شود'); END;

CREATE TRIGGER trg_purchases_item_kind_update BEFORE UPDATE OF item_id ON purchases
WHEN (SELECT kind FROM items WHERE id = NEW.item_id) IS NOT 'raw'
BEGIN SELECT RAISE(ABORT,'خرید باید برای یک ماده خام ثبت شود'); END;

CREATE TRIGGER trg_sales_item_kind_update BEFORE UPDATE OF item_id ON sales
WHEN (SELECT kind FROM items WHERE id = NEW.item_id) IS NOT 'finished'
BEGIN SELECT RAISE(ABORT,'فروش باید برای یک محصول نهایی ثبت شود'); END;

CREATE TRIGGER trg_productions_link BEFORE INSERT ON productions
WHEN (SELECT produces_item_id FROM items WHERE id = NEW.raw_item_id) IS NOT NEW.product_item_id
BEGIN SELECT RAISE(ABORT,'محصول با محصول نهاییِ مرتبط با ماده خام مطابقت ندارد'); END;

CREATE TRIGGER trg_productions_link_update BEFORE UPDATE OF raw_item_id, product_item_id ON productions
WHEN (SELECT produces_item_id FROM items WHERE id = NEW.raw_item_id) IS NOT NEW.product_item_id
BEGIN SELECT RAISE(ABORT,'محصول با محصول نهاییِ مرتبط با ماده خام مطابقت ندارد'); END;

CREATE INDEX idx_purchases_supplier ON purchases (supplier_id, business_date);
CREATE INDEX idx_sales_customer     ON sales (customer_id, business_date);

-- ---------------------------------------------------------------------
-- 4. CASH LEDGER (append-only)
--    amount_minor is the physical amount in currency. txn_value_minor is
--    its signed equivalent in the source document currency. The sum must
--    equal the full document total before confirmation.
-- ---------------------------------------------------------------------
CREATE TABLE cash_movements (
  id              INTEGER PRIMARY KEY,
  occurred_at     TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now')),
  business_date   TEXT    NOT NULL CHECK (business_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  currency        TEXT    NOT NULL CHECK (currency IN ('USD','AFN')),
  amount_minor    INTEGER NOT NULL CHECK (amount_minor <> 0),
  movement_type   TEXT    NOT NULL CHECK (movement_type IN
                    ('opening','sale','purchase','expense','exchange','void')),
  source_table    TEXT    CHECK (source_table IN ('purchases','sales','expenses','currency_exchanges')),
  source_id       INTEGER,
  rate_micro      INTEGER CHECK (rate_micro IS NULL OR rate_micro > 0),
  txn_value_minor INTEGER,
  reverses_id     INTEGER REFERENCES cash_movements(id) ON DELETE RESTRICT,
  note            TEXT,
  CHECK ((source_table IS NULL) = (source_id IS NULL)),
  CHECK ((movement_type = 'opening') = (source_table IS NULL)),
  CHECK ((movement_type = 'void') = (reverses_id IS NOT NULL))
);
CREATE INDEX idx_cash_date   ON cash_movements (business_date, currency);
CREATE INDEX idx_cash_source ON cash_movements (source_table, source_id);
CREATE UNIQUE INDEX idx_cash_reverses ON cash_movements (reverses_id) WHERE reverses_id IS NOT NULL;

CREATE TABLE cash_balances (
  currency      TEXT PRIMARY KEY CHECK (currency IN ('USD','AFN')),
  balance_minor INTEGER NOT NULL DEFAULT 0 CHECK (balance_minor >= 0)
);
INSERT INTO cash_balances (currency) VALUES ('USD'), ('AFN');

CREATE TRIGGER trg_cash_no_negative BEFORE INSERT ON cash_movements
WHEN (SELECT balance_minor FROM cash_balances WHERE currency = NEW.currency) + NEW.amount_minor < 0
BEGIN SELECT RAISE(ABORT,'موجودی نقدی این ارز کافی نیست'); END;

CREATE TRIGGER trg_cash_opening_valid BEFORE INSERT ON cash_movements
WHEN NEW.movement_type = 'opening'
 AND (NEW.amount_minor <= 0 OR NEW.rate_micro IS NOT NULL OR NEW.txn_value_minor IS NOT NULL)
BEGIN SELECT RAISE(ABORT,'موجودی نقدی آغازین نباید نرخ تبدیل یا معادل سند داشته باشد'); END;

CREATE TRIGGER trg_cash_source_draft BEFORE INSERT ON cash_movements
WHEN NEW.movement_type NOT IN ('opening','void') AND (
  (NEW.source_table = 'purchases' AND (SELECT status FROM purchases WHERE id=NEW.source_id) IS NOT 'draft')
  OR (NEW.source_table = 'sales' AND (SELECT status FROM sales WHERE id=NEW.source_id) IS NOT 'draft')
  OR (NEW.source_table = 'expenses' AND (SELECT status FROM expenses WHERE id=NEW.source_id) IS NOT 'draft')
  OR (NEW.source_table = 'currency_exchanges' AND
      (SELECT status FROM currency_exchanges WHERE id=NEW.source_id) IS NOT 'draft')
)
BEGIN SELECT RAISE(ABORT,'گردش نقدی باید به یک پیش‌نویس موجود وابسته باشد'); END;

CREATE TRIGGER trg_cash_purchase_valid BEFORE INSERT ON cash_movements
WHEN NEW.source_table = 'purchases' AND NEW.movement_type <> 'void' AND (
  NEW.movement_type <> 'purchase' OR NEW.amount_minor >= 0 OR NEW.txn_value_minor IS NULL
  OR NEW.txn_value_minor >= 0
  OR (NEW.currency <> (SELECT currency FROM purchases WHERE id=NEW.source_id)
      AND NEW.rate_micro IS NULL)
  OR NEW.txn_value_minor IS NOT CASE
       WHEN NEW.currency = (SELECT currency FROM purchases WHERE id=NEW.source_id)
         THEN NEW.amount_minor
       WHEN (SELECT currency FROM purchases WHERE id=NEW.source_id) = 'USD'
         THEN CAST(ROUND(1.0 * NEW.amount_minor * 1000000 / NEW.rate_micro) AS INTEGER)
       ELSE CAST(ROUND(1.0 * NEW.amount_minor * NEW.rate_micro / 1000000) AS INTEGER)
     END
)
BEGIN SELECT RAISE(ABORT,'ارز، نرخ یا مبلغ معادلِ پرداخت خرید معتبر نیست'); END;

CREATE TRIGGER trg_cash_sale_valid BEFORE INSERT ON cash_movements
WHEN NEW.source_table = 'sales' AND NEW.movement_type <> 'void' AND (
  NEW.movement_type <> 'sale' OR NEW.txn_value_minor IS NULL OR NEW.txn_value_minor = 0
  OR (NEW.amount_minor > 0 AND NEW.txn_value_minor < 0)
  OR (NEW.amount_minor < 0 AND NEW.txn_value_minor > 0)
  OR (NEW.currency <> (SELECT currency FROM sales WHERE id=NEW.source_id)
      AND NEW.rate_micro IS NULL)
  OR NEW.txn_value_minor IS NOT CASE
       WHEN NEW.currency = (SELECT currency FROM sales WHERE id=NEW.source_id)
         THEN NEW.amount_minor
       WHEN (SELECT currency FROM sales WHERE id=NEW.source_id) = 'USD'
         THEN CAST(ROUND(1.0 * NEW.amount_minor * 1000000 / NEW.rate_micro) AS INTEGER)
       ELSE CAST(ROUND(1.0 * NEW.amount_minor * NEW.rate_micro / 1000000) AS INTEGER)
     END
)
BEGIN SELECT RAISE(ABORT,'ارز، نرخ یا مبلغ معادلِ دریافت فروش معتبر نیست'); END;

CREATE TRIGGER trg_cash_expense_valid BEFORE INSERT ON cash_movements
WHEN NEW.source_table = 'expenses' AND NEW.movement_type <> 'void' AND (
  NEW.movement_type <> 'expense' OR NEW.amount_minor >= 0 OR NEW.txn_value_minor IS NULL
  OR NEW.txn_value_minor >= 0
  OR (NEW.currency <> (SELECT currency FROM expenses WHERE id=NEW.source_id)
      AND NEW.rate_micro IS NULL)
  OR NEW.txn_value_minor IS NOT CASE
       WHEN NEW.currency = (SELECT currency FROM expenses WHERE id=NEW.source_id)
         THEN NEW.amount_minor
       WHEN (SELECT currency FROM expenses WHERE id=NEW.source_id) = 'USD'
         THEN CAST(ROUND(1.0 * NEW.amount_minor * 1000000 / NEW.rate_micro) AS INTEGER)
       ELSE CAST(ROUND(1.0 * NEW.amount_minor * NEW.rate_micro / 1000000) AS INTEGER)
     END
)
BEGIN SELECT RAISE(ABORT,'ارز، نرخ یا مبلغ معادلِ پرداخت هزینه معتبر نیست'); END;

CREATE TRIGGER trg_cash_exchange_valid BEFORE INSERT ON cash_movements
WHEN NEW.source_table = 'currency_exchanges' AND NEW.movement_type <> 'void' AND (
  NEW.movement_type <> 'exchange' OR NEW.txn_value_minor IS NOT NULL
  OR NEW.rate_micro IS NOT (SELECT rate_micro FROM currency_exchanges WHERE id=NEW.source_id)
  OR NOT (
    (NEW.currency = (SELECT from_currency FROM currency_exchanges WHERE id=NEW.source_id)
      AND NEW.amount_minor = -(SELECT from_amount_minor FROM currency_exchanges WHERE id=NEW.source_id))
    OR
    (NEW.currency = (SELECT to_currency FROM currency_exchanges WHERE id=NEW.source_id)
      AND NEW.amount_minor = (SELECT to_amount_minor FROM currency_exchanges WHERE id=NEW.source_id))
  )
)
BEGIN SELECT RAISE(ABORT,'گردش‌های نقدی با اطلاعات تبدیل ارز مطابقت ندارند'); END;

CREATE TRIGGER trg_cash_void_valid BEFORE INSERT ON cash_movements
WHEN NEW.movement_type = 'void' AND NOT EXISTS (
  SELECT 1 FROM cash_movements original
  WHERE original.id = NEW.reverses_id
    AND original.source_table IS NEW.source_table
    AND original.source_id IS NEW.source_id
    AND original.currency = NEW.currency
    AND NEW.amount_minor = -original.amount_minor
    AND NEW.txn_value_minor IS -original.txn_value_minor
    AND NEW.rate_micro IS original.rate_micro
)
BEGIN SELECT RAISE(ABORT,'گردش برگشتی باید دقیقاً معکوس گردش اصلی باشد'); END;

CREATE TRIGGER trg_cash_apply AFTER INSERT ON cash_movements
BEGIN
  UPDATE cash_balances SET balance_minor = balance_minor + NEW.amount_minor
  WHERE currency = NEW.currency;
END;

CREATE TRIGGER trg_cash_immutable_upd BEFORE UPDATE ON cash_movements
BEGIN SELECT RAISE(ABORT,'دفتر نقدی فقط‌افزودنی است و قابل ویرایش نیست'); END;
CREATE TRIGGER trg_cash_immutable_del BEFORE DELETE ON cash_movements
BEGIN SELECT RAISE(ABORT,'دفتر نقدی فقط‌افزودنی است و قابل حذف نیست'); END;

-- ---------------------------------------------------------------------
-- 5. STOCK LEDGER (append-only, weighted-average valuation)
--    Insert with value columns NULL to value at CURRENT AVERAGE COST
--    (sales, production consumption, adjustments). Provide values for
--    purchases, opening stock, production output and voids.
-- ---------------------------------------------------------------------
CREATE TABLE stock_movements (
  id              INTEGER PRIMARY KEY,
  occurred_at     TEXT    NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now')),
  business_date   TEXT    NOT NULL CHECK (business_date GLOB '[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]'),
  item_id         INTEGER NOT NULL REFERENCES items(id) ON DELETE RESTRICT,
  movement_type   TEXT    NOT NULL CHECK (movement_type IN
                    ('opening','purchase','production_consume','production_output',
                     'sale','adjustment','void')),
  qty_g           INTEGER NOT NULL CHECK (qty_g <> 0),
  value_usd_minor INTEGER,
  value_afn_minor INTEGER,
  source_table    TEXT    CHECK (source_table IN ('purchases','productions','sales')),
  source_id       INTEGER,
  reverses_id     INTEGER REFERENCES stock_movements(id) ON DELETE RESTRICT,
  note            TEXT,
  CHECK ((source_table IS NULL) = (source_id IS NULL)),
  CHECK ((movement_type IN ('opening','adjustment')) = (source_table IS NULL)),
  CHECK ((value_usd_minor IS NULL) = (value_afn_minor IS NULL)),
  CHECK ((movement_type = 'void') = (reverses_id IS NOT NULL)),
  CHECK (movement_type <> 'opening' OR
         (qty_g > 0 AND value_usd_minor IS NOT NULL AND value_afn_minor IS NOT NULL)),
  CHECK (movement_type <> 'adjustment' OR (note IS NOT NULL AND length(trim(note)) > 0))
);
CREATE INDEX idx_stock_item_date ON stock_movements (item_id, business_date);
CREATE INDEX idx_stock_source    ON stock_movements (source_table, source_id);
CREATE UNIQUE INDEX idx_stock_reverses ON stock_movements (reverses_id) WHERE reverses_id IS NOT NULL;

CREATE TRIGGER trg_stock_no_negative BEFORE INSERT ON stock_movements
WHEN (SELECT qty_g FROM inventory_balances WHERE item_id = NEW.item_id) + NEW.qty_g < 0
BEGIN SELECT RAISE(ABORT,'موجودی کالا کافی نیست'); END;

CREATE TRIGGER trg_stock_purchase_valid BEFORE INSERT ON stock_movements
WHEN NEW.source_table = 'purchases' AND NEW.movement_type <> 'void' AND NOT EXISTS (
  SELECT 1 FROM purchases p WHERE p.id=NEW.source_id AND p.status='draft'
    AND NEW.movement_type='purchase' AND NEW.item_id=p.item_id AND NEW.qty_g=p.qty_g
    AND NEW.value_usd_minor IS NOT NULL AND NEW.value_afn_minor IS NOT NULL
    AND NEW.value_usd_minor = CASE p.currency WHEN 'USD' THEN p.total_minor
      ELSE CAST(ROUND(1.0 * p.total_minor * 1000000 / p.rate_micro) AS INTEGER) END
    AND NEW.value_afn_minor = CASE p.currency WHEN 'AFN' THEN p.total_minor
      ELSE CAST(ROUND(1.0 * p.total_minor * p.rate_micro / 1000000) AS INTEGER) END
)
BEGIN SELECT RAISE(ABORT,'مقدار یا ارزش گردش موجودی با پیش‌نویس خرید مطابقت ندارد'); END;

CREATE TRIGGER trg_stock_sale_valid BEFORE INSERT ON stock_movements
WHEN NEW.source_table = 'sales' AND NEW.movement_type <> 'void' AND NOT EXISTS (
  SELECT 1 FROM sales s WHERE s.id=NEW.source_id AND s.status='draft'
    AND NEW.movement_type='sale' AND NEW.item_id=s.item_id AND NEW.qty_g=-s.qty_g
)
BEGIN SELECT RAISE(ABORT,'گردش موجودی با پیش‌نویس فروش مطابقت ندارد'); END;

CREATE TRIGGER trg_stock_production_valid BEFORE INSERT ON stock_movements
WHEN NEW.source_table = 'productions' AND NEW.movement_type <> 'void' AND NOT EXISTS (
  SELECT 1 FROM productions p WHERE p.id=NEW.source_id AND p.status='draft'
    AND (
      (NEW.movement_type='production_consume' AND NEW.item_id=p.raw_item_id
       AND NEW.qty_g=-p.raw_qty_g AND NEW.value_usd_minor IS NULL)
      OR
      (NEW.movement_type='production_output' AND NEW.item_id=p.product_item_id
       AND NEW.qty_g=p.output_qty_g AND NEW.qty_g>0
       AND NEW.value_usd_minor IS NOT NULL AND NEW.value_afn_minor IS NOT NULL)
    )
)
BEGIN SELECT RAISE(ABORT,'گردش موجودی با پیش‌نویس تولید مطابقت ندارد'); END;

CREATE TRIGGER trg_stock_void_valid BEFORE INSERT ON stock_movements
WHEN NEW.movement_type='void' AND NOT EXISTS (
  SELECT 1 FROM stock_movements original
  WHERE original.id=NEW.reverses_id AND original.source_table IS NEW.source_table
    AND original.source_id IS NEW.source_id AND original.item_id=NEW.item_id
    AND NEW.qty_g=-original.qty_g
    AND NEW.value_usd_minor=-original.value_usd_minor
    AND NEW.value_afn_minor=-original.value_afn_minor
)
BEGIN SELECT RAISE(ABORT,'گردش برگشتی موجودی باید دقیقاً معکوس گردش اصلی باشد'); END;

CREATE TRIGGER trg_stock_apply AFTER INSERT ON stock_movements
BEGIN
  UPDATE stock_movements SET
    value_usd_minor = (SELECT CASE
        WHEN b.qty_g = 0 THEN 0
        WHEN NEW.qty_g = -b.qty_g THEN -b.value_usd_minor
        ELSE CAST(ROUND(1.0 * b.value_usd_minor * NEW.qty_g / b.qty_g) AS INTEGER) END
      FROM inventory_balances b WHERE b.item_id = NEW.item_id),
    value_afn_minor = (SELECT CASE
        WHEN b.qty_g = 0 THEN 0
        WHEN NEW.qty_g = -b.qty_g THEN -b.value_afn_minor
        ELSE CAST(ROUND(1.0 * b.value_afn_minor * NEW.qty_g / b.qty_g) AS INTEGER) END
      FROM inventory_balances b WHERE b.item_id = NEW.item_id)
  WHERE id = NEW.id AND value_usd_minor IS NULL;

  UPDATE inventory_balances SET
    qty_g           = qty_g + NEW.qty_g,
    value_usd_minor = value_usd_minor + (SELECT value_usd_minor FROM stock_movements WHERE id = NEW.id),
    value_afn_minor = value_afn_minor + (SELECT value_afn_minor FROM stock_movements WHERE id = NEW.id)
  WHERE item_id = NEW.item_id;
END;

-- Confirmation guards: ledger entries are staged and confirmed atomically by the app.
CREATE TRIGGER trg_purchase_confirm BEFORE UPDATE OF status ON purchases
WHEN OLD.status='draft' AND NEW.status='confirmed' AND (
  COALESCE((SELECT SUM(txn_value_minor) FROM cash_movements
            WHERE source_table='purchases' AND source_id=OLD.id),0) <> -OLD.total_minor
  OR COALESCE((SELECT SUM(qty_g) FROM stock_movements
               WHERE source_table='purchases' AND source_id=OLD.id),0) <> OLD.qty_g
  OR EXISTS (SELECT 1 FROM cash_movements WHERE source_table='purchases'
             AND source_id=OLD.id AND movement_type<>'purchase')
)
BEGIN SELECT RAISE(ABORT,'برای تأیید خرید، پرداخت کامل و افزایش موجودی ماده خام لازم است'); END;

CREATE TRIGGER trg_sale_confirm BEFORE UPDATE OF status ON sales
WHEN OLD.status='draft' AND NEW.status='confirmed' AND (
  COALESCE((SELECT SUM(txn_value_minor) FROM cash_movements
            WHERE source_table='sales' AND source_id=OLD.id),0) <> OLD.total_minor
  OR COALESCE((SELECT SUM(qty_g) FROM stock_movements
               WHERE source_table='sales' AND source_id=OLD.id),0) <> -OLD.qty_g
  OR EXISTS (SELECT 1 FROM cash_movements WHERE source_table='sales'
             AND source_id=OLD.id AND movement_type<>'sale')
)
BEGIN SELECT RAISE(ABORT,'برای تأیید فروش، دریافت کامل وجه و کاهش موجودی محصول لازم است'); END;

CREATE TRIGGER trg_expense_confirm BEFORE UPDATE OF status ON expenses
WHEN OLD.status='draft' AND NEW.status='confirmed' AND
  COALESCE((SELECT SUM(txn_value_minor) FROM cash_movements
            WHERE source_table='expenses' AND source_id=OLD.id),0) <> -OLD.total_minor
BEGIN SELECT RAISE(ABORT,'برای تأیید هزینه، پرداخت کامل لازم است'); END;

CREATE TRIGGER trg_production_confirm BEFORE UPDATE OF status ON productions
WHEN OLD.status='draft' AND NEW.status='confirmed' AND (
  COALESCE((SELECT SUM(qty_g) FROM stock_movements WHERE source_table='productions'
            AND source_id=OLD.id AND movement_type='production_consume'
            AND item_id=OLD.raw_item_id),0) <> -OLD.raw_qty_g
  OR COALESCE((SELECT SUM(qty_g) FROM stock_movements WHERE source_table='productions'
               AND source_id=OLD.id AND movement_type='production_output'
               AND item_id=OLD.product_item_id),0) <> OLD.output_qty_g
  OR (OLD.output_qty_g > 0 AND (
       COALESCE((SELECT SUM(value_usd_minor) FROM stock_movements
                 WHERE source_table='productions' AND source_id=OLD.id
                   AND movement_type='production_consume'),0)
       + COALESCE((SELECT SUM(value_usd_minor) FROM stock_movements
                   WHERE source_table='productions' AND source_id=OLD.id
                     AND movement_type='production_output'),0) <> 0
       OR COALESCE((SELECT SUM(value_afn_minor) FROM stock_movements
                    WHERE source_table='productions' AND source_id=OLD.id
                      AND movement_type='production_consume'),0)
       + COALESCE((SELECT SUM(value_afn_minor) FROM stock_movements
                   WHERE source_table='productions' AND source_id=OLD.id
                     AND movement_type='production_output'),0) <> 0
  ))
)
BEGIN SELECT RAISE(ABORT,'برای تأیید تولید، مقدارها و ارزش ورودی و خروجی باید با هم سازگار باشند'); END;

CREATE TRIGGER trg_exchange_confirm BEFORE UPDATE OF status ON currency_exchanges
WHEN OLD.status='draft' AND NEW.status='confirmed' AND (
  (SELECT COUNT(*) FROM cash_movements WHERE source_table='currency_exchanges'
    AND source_id=OLD.id AND movement_type='exchange') <> 2
  OR COALESCE((SELECT SUM(amount_minor) FROM cash_movements WHERE source_table='currency_exchanges'
               AND source_id=OLD.id AND currency=OLD.from_currency),0) <> -OLD.from_amount_minor
  OR COALESCE((SELECT SUM(amount_minor) FROM cash_movements WHERE source_table='currency_exchanges'
               AND source_id=OLD.id AND currency=OLD.to_currency),0) <> OLD.to_amount_minor
)
BEGIN SELECT RAISE(ABORT,'برای تأیید تبدیل ارز، ثبت هر دو گردش ارزی لازم است'); END;

CREATE TRIGGER trg_exchange_rate_record AFTER UPDATE OF status ON currency_exchanges
WHEN OLD.status='draft' AND NEW.status='confirmed'
BEGIN
  INSERT INTO exchange_rates (effective_at, afn_per_usd_micro, note)
  VALUES (NEW.occurred_at, NEW.rate_micro, 'ثبت‌شده از تبدیل ارز');
END;

CREATE TRIGGER trg_purchase_void_complete BEFORE UPDATE OF status ON purchases
WHEN OLD.status='confirmed' AND NEW.status='voided' AND (
  EXISTS (SELECT 1 FROM cash_movements original
          WHERE original.source_table='purchases' AND original.source_id=OLD.id
            AND original.movement_type<>'void'
            AND NOT EXISTS (SELECT 1 FROM cash_movements reversal
                            WHERE reversal.reverses_id=original.id))
  OR EXISTS (SELECT 1 FROM stock_movements original
             WHERE original.source_table='purchases' AND original.source_id=OLD.id
               AND original.movement_type<>'void'
               AND NOT EXISTS (SELECT 1 FROM stock_movements reversal
                               WHERE reversal.reverses_id=original.id))
)
BEGIN SELECT RAISE(ABORT,'پیش از لغو خرید، همه گردش‌های نقدی و موجودی را معکوس کنید'); END;

CREATE TRIGGER trg_sale_void_complete BEFORE UPDATE OF status ON sales
WHEN OLD.status='confirmed' AND NEW.status='voided' AND (
  EXISTS (SELECT 1 FROM cash_movements original
          WHERE original.source_table='sales' AND original.source_id=OLD.id
            AND original.movement_type<>'void'
            AND NOT EXISTS (SELECT 1 FROM cash_movements reversal
                            WHERE reversal.reverses_id=original.id))
  OR EXISTS (SELECT 1 FROM stock_movements original
             WHERE original.source_table='sales' AND original.source_id=OLD.id
               AND original.movement_type<>'void'
               AND NOT EXISTS (SELECT 1 FROM stock_movements reversal
                               WHERE reversal.reverses_id=original.id))
)
BEGIN SELECT RAISE(ABORT,'پیش از لغو فروش، همه گردش‌های نقدی و موجودی را معکوس کنید'); END;

CREATE TRIGGER trg_expense_void_complete BEFORE UPDATE OF status ON expenses
WHEN OLD.status='confirmed' AND NEW.status='voided' AND EXISTS (
  SELECT 1 FROM cash_movements original WHERE original.source_table='expenses'
    AND original.source_id=OLD.id AND original.movement_type<>'void'
    AND NOT EXISTS (SELECT 1 FROM cash_movements reversal WHERE reversal.reverses_id=original.id)
)
BEGIN SELECT RAISE(ABORT,'پیش از لغو هزینه، همه گردش‌های نقدی را معکوس کنید'); END;

CREATE TRIGGER trg_exchange_void_complete BEFORE UPDATE OF status ON currency_exchanges
WHEN OLD.status='confirmed' AND NEW.status='voided' AND EXISTS (
  SELECT 1 FROM cash_movements original WHERE original.source_table='currency_exchanges'
    AND original.source_id=OLD.id AND original.movement_type<>'void'
    AND NOT EXISTS (SELECT 1 FROM cash_movements reversal WHERE reversal.reverses_id=original.id)
)
BEGIN SELECT RAISE(ABORT,'پیش از لغو تبدیل ارز، هر دو گردش نقدی را معکوس کنید'); END;

CREATE TRIGGER trg_production_void_complete BEFORE UPDATE OF status ON productions
WHEN OLD.status='confirmed' AND NEW.status='voided' AND EXISTS (
  SELECT 1 FROM stock_movements original WHERE original.source_table='productions'
    AND original.source_id=OLD.id AND original.movement_type<>'void'
    AND NOT EXISTS (SELECT 1 FROM stock_movements reversal WHERE reversal.reverses_id=original.id)
)
BEGIN SELECT RAISE(ABORT,'پیش از لغو تولید، همه گردش‌های موجودی را معکوس کنید'); END;

CREATE TRIGGER trg_stock_immutable_upd BEFORE UPDATE ON stock_movements
WHEN OLD.value_usd_minor IS NOT NULL
BEGIN SELECT RAISE(ABORT,'دفتر موجودی فقط‌افزودنی است و قابل ویرایش نیست'); END;
CREATE TRIGGER trg_stock_immutable_del BEFORE DELETE ON stock_movements
BEGIN SELECT RAISE(ABORT,'دفتر موجودی فقط‌افزودنی است و قابل حذف نیست'); END;

-- ---------------------------------------------------------------------
-- 6. BACKUP LOG
-- ---------------------------------------------------------------------
CREATE TABLE backup_log (
  id         INTEGER PRIMARY KEY,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%SZ','now')),
  kind       TEXT NOT NULL CHECK (kind IN ('export','restore')),
  note       TEXT
);

-- ---------------------------------------------------------------------
-- 7. VIEWS
-- ---------------------------------------------------------------------
CREATE VIEW v_purchases AS
SELECT p.*, i.name AS item_name,
  CASE p.currency WHEN 'USD' THEN p.total_minor
       ELSE CAST(ROUND(1.0 * p.total_minor * 1000000 / p.rate_micro) AS INTEGER) END AS total_usd_minor,
  CASE p.currency WHEN 'AFN' THEN p.total_minor
       ELSE CAST(ROUND(1.0 * p.total_minor * p.rate_micro / 1000000) AS INTEGER) END AS total_afn_minor
FROM purchases p JOIN items i ON i.id = p.item_id;

CREATE VIEW v_expenses AS
SELECT e.*, c.name AS category_name,
  CASE e.currency WHEN 'USD' THEN e.total_minor
       ELSE CAST(ROUND(1.0 * e.total_minor * 1000000 / e.rate_micro) AS INTEGER) END AS total_usd_minor,
  CASE e.currency WHEN 'AFN' THEN e.total_minor
       ELSE CAST(ROUND(1.0 * e.total_minor * e.rate_micro / 1000000) AS INTEGER) END AS total_afn_minor
FROM expenses e JOIN expense_categories c ON c.id = e.category_id;

CREATE VIEW v_productions AS
SELECT pr.*,
  (pr.raw_qty_g - pr.output_qty_g) AS loss_g,
  rm.name AS raw_name, fp.name AS product_name,
  COALESCE((SELECT -SUM(sm.value_usd_minor) FROM stock_movements sm
            WHERE sm.source_table='productions' AND sm.source_id=pr.id AND sm.item_id=pr.raw_item_id),0) AS cost_usd_minor,
  COALESCE((SELECT -SUM(sm.value_afn_minor) FROM stock_movements sm
            WHERE sm.source_table='productions' AND sm.source_id=pr.id AND sm.item_id=pr.raw_item_id),0) AS cost_afn_minor
FROM productions pr
JOIN items rm ON rm.id = pr.raw_item_id
JOIN items fp ON fp.id = pr.product_item_id;

CREATE VIEW v_sales AS
SELECT s.*, i.name AS item_name,
  CASE s.currency WHEN 'USD' THEN s.total_minor
       ELSE CAST(ROUND(1.0 * s.total_minor * 1000000 / s.rate_micro) AS INTEGER) END AS revenue_usd_minor,
  CASE s.currency WHEN 'AFN' THEN s.total_minor
       ELSE CAST(ROUND(1.0 * s.total_minor * s.rate_micro / 1000000) AS INTEGER) END AS revenue_afn_minor,
  COALESCE((SELECT -SUM(sm.value_usd_minor) FROM stock_movements sm
            WHERE sm.source_table='sales' AND sm.source_id=s.id),0) AS cogs_usd_minor,
  COALESCE((SELECT -SUM(sm.value_afn_minor) FROM stock_movements sm
            WHERE sm.source_table='sales' AND sm.source_id=s.id),0) AS cogs_afn_minor
FROM sales s JOIN items i ON i.id = s.item_id;

CREATE VIEW v_inventory AS
SELECT
  i.id AS item_id, i.kind, i.name,
  b.qty_g AS available_g,
  b.value_usd_minor, b.value_afn_minor,
  CASE WHEN b.qty_g > 0 THEN CAST(ROUND(1000.0 * b.value_usd_minor / b.qty_g) AS INTEGER) END AS avg_cost_per_kg_usd_minor,
  CASE WHEN b.qty_g > 0 THEN CAST(ROUND(1000.0 * b.value_afn_minor / b.qty_g) AS INTEGER) END AS avg_cost_per_kg_afn_minor,
  COALESCE(SUM(CASE WHEN m.source_table='purchases'  THEN m.qty_g END),0)  AS total_purchased_g,
  COALESCE(-SUM(CASE WHEN m.source_table='productions' AND i.kind='raw'      THEN m.qty_g END),0) AS total_consumed_g,
  COALESCE(SUM(CASE WHEN m.source_table='productions' AND i.kind='finished' THEN m.qty_g END),0) AS total_produced_g,
  COALESCE(-SUM(CASE WHEN m.source_table='sales'     THEN m.qty_g END),0)  AS total_sold_g,
  COALESCE(SUM(CASE WHEN m.movement_type='adjustment' THEN m.qty_g END),0) AS total_adjusted_g,
  CASE WHEN COALESCE(i.low_stock_threshold_g,(SELECT default_low_stock_g FROM settings WHERE id=1)) > 0
        AND b.qty_g <= COALESCE(i.low_stock_threshold_g,(SELECT default_low_stock_g FROM settings WHERE id=1))
       THEN 1 ELSE 0 END AS is_low_stock,
  i.is_active
FROM items i
JOIN inventory_balances b ON b.item_id = i.id
LEFT JOIN stock_movements m ON m.item_id = i.id
GROUP BY i.id;

CREATE VIEW v_cash_daily AS
SELECT business_date, currency, movement_type,
       SUM(CASE WHEN amount_minor > 0 THEN amount_minor ELSE 0 END) AS cash_in_minor,
       SUM(CASE WHEN amount_minor < 0 THEN -amount_minor ELSE 0 END) AS cash_out_minor,
       SUM(amount_minor) AS net_minor
FROM cash_movements
GROUP BY business_date, currency, movement_type;

CREATE VIEW v_cash_total AS
WITH r AS (SELECT afn_per_usd_micro AS rate FROM exchange_rates ORDER BY effective_at DESC, id DESC LIMIT 1),
     bal AS (SELECT
        COALESCE(SUM(CASE WHEN currency='USD' THEN balance_minor END),0) AS usd,
        COALESCE(SUM(CASE WHEN currency='AFN' THEN balance_minor END),0) AS afn
      FROM cash_balances)
SELECT s.global_currency, bal.usd AS usd_minor, bal.afn AS afn_minor, r.rate AS rate_micro,
  CASE s.global_currency
    WHEN 'USD' THEN bal.usd + CASE
      WHEN bal.afn = 0 THEN 0
      WHEN r.rate IS NULL THEN NULL
      ELSE CAST(ROUND(1.0 * bal.afn * 1000000 / r.rate) AS INTEGER) END
    ELSE bal.afn + CASE
      WHEN bal.usd = 0 THEN 0
      WHEN r.rate IS NULL THEN NULL
      ELSE CAST(ROUND(1.0 * bal.usd * r.rate / 1000000) AS INTEGER) END
  END AS total_minor
FROM settings s, bal LEFT JOIN r ON 1=1
WHERE s.id = 1;

-- ---- CASH SETTLEMENT INTEGRITY CHECKS (each should return ZERO rows) --
CREATE VIEW v_unbalanced_cash_documents AS
SELECT 'purchases' AS doc_table, p.id AS doc_id, p.status,
       CASE p.status WHEN 'confirmed' THEN -p.total_minor ELSE 0 END AS expected_minor,
       COALESCE((SELECT SUM(c.txn_value_minor) FROM cash_movements c
                 WHERE c.source_table='purchases' AND c.source_id=p.id),0) AS actual_minor
FROM purchases p
UNION ALL
SELECT 'sales', s.id, s.status,
       CASE s.status WHEN 'confirmed' THEN s.total_minor ELSE 0 END,
       COALESCE((SELECT SUM(c.txn_value_minor) FROM cash_movements c
                 WHERE c.source_table='sales' AND c.source_id=s.id),0)
FROM sales s
UNION ALL
SELECT 'expenses', e.id, e.status,
       CASE e.status WHEN 'confirmed' THEN -e.total_minor ELSE 0 END,
       COALESCE((SELECT SUM(c.txn_value_minor) FROM cash_movements c
                 WHERE c.source_table='expenses' AND c.source_id=e.id),0)
FROM expenses e;

CREATE VIEW v_unbalanced_exchanges AS
SELECT x.id AS exchange_id, x.status, x.from_currency AS currency,
       CASE x.status WHEN 'confirmed' THEN -x.from_amount_minor ELSE 0 END AS expected_minor,
       COALESCE((SELECT SUM(c.amount_minor) FROM cash_movements c
                 WHERE c.source_table='currency_exchanges' AND c.source_id=x.id
                   AND c.currency=x.from_currency),0) AS actual_minor
FROM currency_exchanges x
UNION ALL
SELECT x.id, x.status, x.to_currency,
       CASE x.status WHEN 'confirmed' THEN x.to_amount_minor ELSE 0 END,
       COALESCE((SELECT SUM(c.amount_minor) FROM cash_movements c
                 WHERE c.source_table='currency_exchanges' AND c.source_id=x.id
                   AND c.currency=x.to_currency),0)
FROM currency_exchanges x;

CREATE VIEW v_cash_balance_mismatch AS
SELECT b.currency, b.balance_minor AS cached_minor,
       COALESCE(SUM(m.amount_minor),0) AS ledger_minor
FROM cash_balances b
LEFT JOIN cash_movements m ON m.currency=b.currency
GROUP BY b.currency
HAVING cached_minor <> ledger_minor;

CREATE VIEW v_inventory_balance_mismatch AS
SELECT b.item_id, b.qty_g AS cached_qty_g, COALESCE(SUM(m.qty_g),0) AS ledger_qty_g,
       b.value_usd_minor AS cached_usd_minor, COALESCE(SUM(m.value_usd_minor),0) AS ledger_usd_minor,
       b.value_afn_minor AS cached_afn_minor, COALESCE(SUM(m.value_afn_minor),0) AS ledger_afn_minor
FROM inventory_balances b
LEFT JOIN stock_movements m ON m.item_id=b.item_id
GROUP BY b.item_id
HAVING cached_qty_g <> ledger_qty_g
    OR cached_usd_minor <> ledger_usd_minor
    OR cached_afn_minor <> ledger_afn_minor;

-- ---- PROFIT & LOSS (accrual: recognised on the deal date) -------------
CREATE VIEW v_pl_daily AS
SELECT d.business_date,
  COALESCE(SUM(sv.revenue_usd_minor),0) AS revenue_usd_minor,
  COALESCE(SUM(sv.revenue_afn_minor),0) AS revenue_afn_minor,
  COALESCE(SUM(sv.cogs_usd_minor),0)    AS cogs_usd_minor,
  COALESCE(SUM(sv.cogs_afn_minor),0)    AS cogs_afn_minor,
  (SELECT COALESCE(SUM(total_usd_minor),0) FROM v_expenses e WHERE e.status='confirmed' AND e.business_date=d.business_date) AS opex_usd_minor,
  (SELECT COALESCE(SUM(total_afn_minor),0) FROM v_expenses e WHERE e.status='confirmed' AND e.business_date=d.business_date) AS opex_afn_minor
FROM (SELECT business_date FROM sales WHERE status='confirmed'
      UNION SELECT business_date FROM expenses WHERE status='confirmed') d
LEFT JOIN v_sales sv ON sv.business_date = d.business_date AND sv.status='confirmed'
GROUP BY d.business_date;

PRAGMA user_version = 3;
