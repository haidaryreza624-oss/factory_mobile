# Prompt 00 — Inspect the Existing Project Before Changing Anything

Act as a senior product engineer and inspect the existing Factory MIS project. The project setup is already complete. **Do not recreate the project, replace its framework, reinstall it from scratch, or perform generic setup tasks.**

## Goal
Understand the current codebase, identify what is already implemented, and create a safe, evidence-based plan for completing the Persian-language factory management application.

## Instructions
1. Inspect the repository structure, package scripts, framework, routing, UI library, styling system, database schema, ORM, authentication, existing components, and current pages.
2. Read the existing project documentation and relevant source files before making changes.
3. Run the existing checks that are available (for example lint, typecheck, tests, and build). Do not modify code just to make the inspection appear successful.
4. Identify incomplete, broken, duplicated, inconsistent, or placeholder functionality.
5. Map the existing application against the required modules:
   - Dashboard
   - Basic Information
   - Purchases
   - Production
   - Inventory Management
   - Sales
   - Suppliers & Customers
   - Cash Management
   - Expenses
   - Reports & Analytics
   - Settings
6. Identify the existing database entities and how transactions currently affect inventory and cash.
7. Check the current UI carefully. Identify generic template patterns, excessive cards, weak typography, poor spacing, inconsistent components, fake charts, placeholder data, and any visual details that make it look like a generic AI-generated dashboard.
8. Check language handling, Persian text, right-to-left layout, Persian/Arabic character normalization, date handling, number formatting, and currency formatting.
9. Do not assume that the project uses any particular framework or database. Work with what is already present unless there is a compelling, documented reason to change it.
10. Do not make broad code changes during this inspection stage. Only make minimal changes if needed to run an existing diagnostic, and explain them.

## Product requirements to keep in mind
- This is a one-person factory management application.
- The owner is the only operator; do not add employee, role hierarchy, payroll, or HR modules unless they already exist for a necessary technical reason.
- Purchases, sales, and expenses are fully paid cash transactions. No credit, receivables, payables, debts, partial outstanding balances, refunds, or supplier/customer settlement workflows.
- USD and AFN are supported. There are two separate physical cash balances, one USD and one AFN.
- One global currency (USD or AFN) is selected for default document pricing and consolidated reporting.
- A transaction can be settled or received in USD, AFN, or a combination of both, with an explicit exchange rate when currencies differ.
- Raw materials and finished products are measured in kilograms.
- Each raw material maps to one finished product.
- Production records raw material input, finished product output, and production loss.
- Expenses cover electricity, transportation, repairs and maintenance, rent, and other factory operating expenses.
- Supplier and customer records are optional; a transaction may use a manually entered name.
- The interface and all user-facing content must be Persian and RTL.

## Required output
Create `PROJECT_INSPECTION.md` in the repository containing:
- Existing stack and architecture discovered.
- Existing features and their status.
- Existing data model and transaction flow.
- Existing Persian/RTL support assessment.
- Bugs, risks, and missing requirements.
- A prioritized implementation plan divided into the stages in the following prompt files.
- Existing checks and their results.

Do not start implementing the entire product in this stage. Finish with a concise summary of findings and the next recommended stage.
