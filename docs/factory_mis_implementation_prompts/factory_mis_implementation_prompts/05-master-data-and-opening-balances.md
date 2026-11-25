# Prompt 05 — Implement Basic Information and Opening Balances

Implement the factory's master data and initial balances.

## Raw materials
The owner can:
- Create a raw material.
- Edit its name and relevant details.
- Activate/deactivate it.
- Search and view its current stock.

Use Persian labels and preserve Persian names.

## Finished products
The owner can:
- Create a finished product.
- Edit its name and relevant details.
- Activate/deactivate it.
- Search and view its current stock.

## Raw material to finished product relationship
Each raw material is associated with exactly one finished product. Make this relationship easy to create, understand, and update safely. Do not introduce multi-stage manufacturing or a complex bill-of-materials system.

## Suppliers and customers
Allow the owner to register and manage supplier and customer records. These records are optional conveniences. The purchase and sales flows must still allow a manually entered party name without forcing the owner to create a permanent contact.

## Opening balances
Provide a guided initial setup for:
- Opening raw material quantities in kg.
- Opening finished product quantities in kg.
- Opening USD cash.
- Opening AFN cash.
- Opening inventory valuation information if required by the existing costing model.

Opening cash and opening inventory are starting balances, not sales revenue, purchases, or operating expenses. Make this distinction clear in the UI and reports.

## Safety and usability
- Validate required names and relationships.
- Prevent accidental duplicate records where appropriate.
- Do not allow deactivation to break historical records.
- Do not delete master data referenced by confirmed transactions.
- Show confirmation before applying opening balances.
- Clearly distinguish initial balances from later operational transactions.

## Deliverable
Complete Persian CRUD screens, search, detail views, and opening-balance flows. Verify that the records persist and are available in the relevant transaction forms.
