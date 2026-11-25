# Prompt 07 — Implement Production and Inventory Management

Implement the factory's simple one-raw-material-to-one-finished-product production workflow and its inventory views.

## A. Production

The owner records:
- Production date.
- Raw material.
- Associated finished product.
- Raw material input quantity in kg.
- Finished product output quantity in kg.
- Calculated production loss in kg.

Production loss = raw material input − finished product output.

Validate that:
- Input quantity is greater than zero.
- Output quantity is greater than or equal to zero.
- Output does not exceed input unless the business explicitly allows a documented exception.
- Sufficient raw material stock exists.
- The selected raw material has an associated finished product.

### Confirmation effects
When production is confirmed:
- Raw material stock decreases by input quantity.
- Finished product stock increases by output quantity.
- Production loss is recorded.
- Production history is updated.
- No cash account changes.

Provide a clear production history with date filters and a detail view. Confirmed production records must be reversed through an auditable correction/cancellation flow rather than silently deleted.

## B. Inventory management

Create clear views for:

### Raw material inventory
- Material name.
- Current quantity in kg.
- Quantity purchased.
- Quantity consumed in production.
- Adjustments.
- Movement history.

### Finished product inventory
- Product name.
- Current quantity in kg.
- Quantity produced.
- Quantity sold.
- Adjustments.
- Movement history.

### Inventory behavior
- Purchases increase raw material stock.
- Production decreases raw material stock and increases finished product stock.
- Sales decrease finished product stock.
- All inventory movements must have a clear source and date.
- Never let stock become negative through normal purchase, production, or sale workflows.
- Support low-stock thresholds and clear Persian warnings.
- If manual stock adjustment is supported, require a reason and preserve an audit trail.

## Cost visibility
If the existing project supports inventory costing, preserve a consistent costing approach so raw material cost flows into finished product cost and sales cost of goods sold. Do not display fabricated product costs or profit when cost information is incomplete.

## Persian UI
All quantities, units, filters, movement descriptions, warnings, and forms must be Persian and RTL.

## Acceptance tests
Test purchase-to-stock, production consumption/output/loss, insufficient raw stock, sale-related stock reduction, adjustments, and reversal behavior.
