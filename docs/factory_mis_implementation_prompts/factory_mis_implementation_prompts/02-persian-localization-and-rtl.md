# Prompt 02 — Complete Persian Localization and RTL Behavior

Work inside the existing application. Do not recreate project setup.

## Goal
Make the application genuinely Persian-first, not an English application with translated navigation labels.

## Mandatory language behavior
- Every visible interface element must be Persian: navigation, headings, buttons, forms, tables, dialogs, tooltips, notifications, validation errors, loading states, empty states, chart labels, exports, and print views.
- Default interface direction is RTL.
- Persian is the default and primary language. Do not expose English technical terms to the owner unless they are unavoidable brand/model identifiers.
- Persist Persian user-entered names, descriptions, notes, and labels as entered. Do not store an English translation instead of the Persian value.
- Use consistent Persian terminology throughout the application. Avoid switching between synonyms for the same concept.
- Normalize Arabic Yeh/Kaf variants for searching where appropriate, without destructively changing the original displayed text.
- Ensure Persian text does not break in mixed-content fields containing Latin codes, USD, AFN, numbers, or phone numbers.

## Dates, numbers, and currencies
- Use the Persian calendar (Jalali) for date display and date selection throughout the UI.
- Store dates using the existing backend's correct date representation; convert for Persian display at the UI boundary. Do not store a formatted Persian date string as the canonical date value.
- Format quantities and financial numbers using Persian digits consistently in the UI.
- Support decimal quantities where physically appropriate.
- Display units clearly in Persian, especially کیلوگرم.
- Display AFN and USD clearly and consistently. Do not rely on ambiguous currency symbols alone.
- Financial amounts in the selected global currency should be clearly distinguished from actual USD and AFN cash balances.
- Use correct Persian typography, punctuation, and spacing. Avoid awkward machine-translated phrasing.

## RTL quality
- Apply RTL at the application shell and ensure all pages inherit it.
- Review sidebars, navigation, breadcrumbs, forms, tables, pagination, charts, drawers, dialogs, dropdowns, and date pickers.
- Icons that imply direction (back, forward, chevrons, breadcrumbs) must behave correctly in RTL.
- Align Persian text naturally. Do not blindly mirror icons that are not directional.
- Ensure keyboard focus order and form navigation remain sensible.
- Check responsive layouts at desktop, tablet, and mobile widths.

## Acceptance checks
- No accidental English copy remains in user-facing pages.
- No clipped, overlapping, or incorrectly aligned Persian text.
- Persian digits and date formatting are consistent.
- Search finds Persian records even when users type common Arabic/Persian character variants.
- Forms preserve Persian input correctly after save and reload.
- Tables, charts, and print/export views remain legible in RTL.

## Deliverable
Implement and verify Persian-first localization across the existing app. Add a short `PERSIAN_UI_CHECKLIST.md` documenting the checks performed and any known limitations.
