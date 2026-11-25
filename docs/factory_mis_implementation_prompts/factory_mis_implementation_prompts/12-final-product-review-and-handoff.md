# Prompt 12 — Final Product Review and Handoff

Perform a final product-level review of the completed Factory MIS.

## Review the product as a whole
Confirm that the application provides a connected workflow for:
- Initial factory information and opening balances.
- Raw material purchasing.
- Production.
- Raw and finished inventory.
- Finished product sales.
- Supplier and customer history.
- USD and AFN cash management.
- Currency exchange.
- Factory operating expenses.
- Dashboard and reports.

## Verify the intended product boundaries
The application is for one owner/operator. It must not drift into a generic ERP.

Do not add:
- Employee or payroll management.
- Credit purchasing or credit sales.
- Customer debt or supplier debt management.
- Refund workflows.
- Accounts receivable or payable.
- Arbitrary miscellaneous cash income or expense features.
- Complex manufacturing stages or multi-material recipes.

## Persian-first acceptance review
Inspect every route and every major interaction. Confirm:
- Persian is used throughout the user interface.
- User-entered Persian data is stored and displayed correctly.
- RTL layout is consistent.
- Persian dates and number formatting are correct.
- USD and AFN remain clearly distinguishable.
- No accidental English placeholder text remains.
- Persian text is not clipped or broken in tables, forms, charts, dialogs, and receipts.

## Business acceptance review
Confirm:
- Purchases, sales, and expenses are fully paid at confirmation.
- Mixed USD/AFN allocations work.
- Explicit exchange rates are preserved.
- Actual USD and AFN cash balances remain separate.
- No outgoing transaction makes a cash account negative.
- Purchases, production, and sales update inventory correctly.
- Production records input, output, and loss.
- Currency exchange does not count as revenue or expense.
- Reports use the global currency for consolidated figures without destroying original transaction data.
- Historical records remain intact after settings changes.

## UX acceptance review
Confirm that a factory owner can understand the navigation without training, complete common tasks quickly, and find transaction history easily. Ensure that the design is modern, coherent, and intentionally designed rather than a generic AI-generated template.

## Final handoff
Update the project's documentation with:
- What the application does.
- The available modules.
- The key business rules.
- How to run the existing project using its current setup.
- Any required environment configuration already used by the project.
- Known limitations and future improvements.

Do not perform a fresh project setup. Do not claim features or tests that are not actually complete. Finish with a concise implementation summary and a list of any remaining issues.
