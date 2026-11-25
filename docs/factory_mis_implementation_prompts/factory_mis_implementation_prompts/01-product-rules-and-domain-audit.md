# Prompt 01 — Establish the Product Rules and Domain Model

Use the inspection findings and the existing project architecture. Do not set up a new project.
Read the docs/Factory MIS v2_ EERD.md and docs/Factory MIS v2_ Operation Flows.md and docs/factory_mis_schema_v2.sql as refenrence 

## Goal
Make the application behave like the actual factory described below. First audit the current domain model and business rules, then make the smallest coherent changes needed to support them. Do not build a generic ERP.

## Factory operating model
The application is for one owner-operated factory. The owner personally records purchases, production, sales, cash movements, and operating expenses.

### Non-negotiable rules
- One owner/operator; no employee management, payroll, attendance, or department workflows.
- Purchases, sales, and expenses are cash-only and fully settled at confirmation.
- No credit purchases or sales.
- No customer debts, supplier debts, accounts receivable, accounts payable, or outstanding balances.
- No customer refunds or supplier refunds.
- No wages or payroll.
- No arbitrary miscellaneous cash income or cash expense feature.
- Permitted operating expenses: electricity, transportation, repairs and maintenance, rent, and other factory operating expenses.
- Raw materials and finished products use kg.
- Every raw material is associated with one finished product.
- Production records input kg, output kg, and calculated loss.
- Supplier/customer master records are optional. A purchase or sale can use a typed name without creating a permanent contact.
- USD and AFN are supported as actual cash currencies.
- The owner selects one global currency, USD or AFN. It is the default currency for new financial document prices and the consolidated reporting currency.
- The physical USD and AFN cash balances remain separate.
- A purchase, sale, or expense can be settled in one currency or split across USD and AFN.
- When a payment currency differs from the document/global currency, the owner must provide or select an explicit exchange rate.
- Never silently assume an exchange rate or combine unlike currencies without conversion.

## Domain concepts
Clearly distinguish:
1. Global/reporting currency.
2. Document currency used to price a purchase, sale, or expense.
3. Actual cash currency physically received or paid.
4. Reporting equivalent converted into the global currency.

Preserve the currency and exchange-rate context of historical records. A later change to the global currency must not rewrite old transaction amounts or exchange rates.

## Required work
1. Compare existing entities, enums, validations, and workflows with these rules.
2. Remove or disable user-facing flows that contradict the rules, such as credit, debt, refund, payroll, or arbitrary cash income.
3. Ensure each raw material has one associated finished product, and the UI makes this relationship understandable.
4. Define clear transaction states. Drafts may be edited; confirmed financial/inventory records must not be silently overwritten or hard-deleted.
5. Confirm that a confirmed purchase, sale, or expense is fully settled at the moment of confirmation.
6. Make cancellation of a confirmed transaction an auditable reversal, not deletion.
7. Document any domain decision that cannot safely be inferred from the existing project.

## Persian language requirement
All user-facing labels, statuses, validation messages, help text, notifications, empty states, and transaction descriptions must be Persian. Store user-entered names and descriptions in Persian exactly as entered, except for safe normalization needed for search (for example, Persian/Arabic character variants). Do not translate or transliterate user-entered Persian data into English.

## Deliverables
- Update the existing domain model and business logic only where needed.
- Add or update a concise `DOMAIN_RULES.md` describing the final product behavior in plain language.
- Add tests for the critical business rules.
- Do not move on to visual redesign until the domain rules are coherent.
