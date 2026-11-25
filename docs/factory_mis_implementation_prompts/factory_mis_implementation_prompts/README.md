# Factory MIS — AI Agent Implementation Prompts

These prompts are intended to be given to a coding AI agent **one at a time, in numerical order**.

The project is already set up. The prompts explicitly tell the agent not to recreate the project or repeat setup work.

## Recommended use

1. Give the agent `00-inspect-existing-project.md` first.
2. Let it inspect the repository and produce `PROJECT_INSPECTION.md`.
3. Review its findings before allowing implementation.
4. Continue with prompts `01` through `12` sequentially.
5. After each stage, review the changes and run the checks before moving on.
6. If the repository already contains a working feature, the agent should inspect and improve it rather than rebuilding it unnecessarily.

## Important product constraints

- Persian-first interface and Persian user-entered data.
- Full RTL layout.
- Persian calendar and Persian number presentation.
- One owner/operator.
- Cash-only purchases, sales, and expenses.
- Separate physical USD and AFN cash balances.
- One global reporting/default currency, USD or AFN.
- Mixed-currency payment/receipt with explicit exchange rates.
- Raw materials and finished products measured in kg.
- One raw material maps to one finished product.
- No debt, credit, refunds, payroll, or employee-management modules.

## Prompt sequence

| File | Stage |
|---|---|
| `00-inspect-existing-project.md` | Inspect current project |
| `01-product-rules-and-domain-audit.md` | Domain rules |
| `02-persian-localization-and-rtl.md` | Persian and RTL |
| `03-design-system-and-app-shell.md` | Visual design and shell |
| `04-dashboard-and-settings.md` | Dashboard and settings |
| `05-master-data-and-opening-balances.md` | Basic information |
| `06-purchases-and-cash-payment.md` | Purchases |
| `07-production-and-inventory.md` | Production and inventory |
| `08-sales-and-customer-history.md` | Sales |
| `09-cash-management-and-expenses.md` | Cash and expenses |
| `10-reports-and-financial-consistency.md` | Reports |
| `11-quality-assurance-security-and-polish.md` | QA and polish |
| `12-final-product-review-and-handoff.md` | Final review |
