# Prompt 11 — End-to-End QA, Security, Accessibility, and Product Polish

The application is feature-complete. Now test it as a real owner would use it, find defects, and refine the experience. Do not add unrelated features.

## End-to-end business scenarios
Run the following complete workflows using persisted data:

1. Configure global currency and opening USD/AFN cash balances.
2. Add a raw material and its associated finished product.
3. Register a supplier, then create another purchase using a manually entered supplier name.
4. Make a purchase paid entirely in AFN.
5. Make a purchase paid entirely in USD.
6. Make a mixed-currency purchase using an explicit exchange rate.
7. Confirm that raw material stock and both cash balances update correctly.
8. Record production input, output, and loss.
9. Confirm raw material and finished product stock updates.
10. Sell finished product with an AFN receipt.
11. Sell finished product with a USD receipt.
12. Record a mixed-currency sale receipt.
13. Record expenses in both currencies and a mixed-currency expense.
14. Exchange USD to AFN and AFN to USD.
15. Review dashboard, transaction histories, cash balances, inventory, and reports.
16. Cancel an eligible confirmed transaction and verify the reversal.
17. Change the global currency under the supported controlled behavior and verify historical data remains intact.

## Validation and reliability
- Prevent negative cash balances for outgoing payments.
- Prevent negative stock in normal purchase/production/sale flows.
- Prevent incomplete payment allocations.
- Prevent invalid or missing exchange rates where required.
- Prevent duplicate form submission.
- Ensure financial and inventory effects happen together; partial updates must not leave inconsistent data.
- Ensure failures show clear Persian messages.
- Ensure drafts and confirmed records have correct edit/cancel behavior.
- Check empty, loading, error, and success states.

## Security and access
- Verify that the existing authentication and authorization model protects the application.
- Since this is a single-owner application, do not invent a complex multi-employee permission system.
- Validate all inputs on the server, not only in the browser.
- Protect sensitive operations and prevent unauthorized data access.
- Do not expose secrets or internal errors to the UI.

## Accessibility and responsive behavior
- Test keyboard navigation and visible focus.
- Check color contrast and readable typography.
- Check RTL behavior on desktop, tablet, and mobile.
- Ensure tables and forms remain usable on narrow screens.
- Ensure dialogs and menus work with keyboard and touch.

## Visual quality review
Review the actual rendered application. Remove remaining generic AI-dashboard patterns, inconsistent spacing, placeholder graphics, fake metrics, and redundant cards. Improve visual hierarchy and data readability. Keep the interface restrained, modern, and purposeful.

## Required final checks
Run the existing lint, typecheck, test, and production build commands. Fix relevant failures. Do not claim checks passed unless they were actually run.

## Deliverable
Create `FINAL_QA_REPORT.md` with:
- Scenarios tested.
- Results and defects fixed.
- Remaining known limitations.
- Commands run and their actual results.
- Confirmation that Persian and RTL were reviewed throughout the application.
