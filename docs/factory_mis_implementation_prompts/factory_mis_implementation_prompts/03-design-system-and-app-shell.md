# Prompt 03 — Design a Distinctive, Modern Persian Application Interface

Use the existing project and its installed UI/styling tools. Do not replace the stack.

## Goal
Create a polished, modern, professional interface for a real factory owner. The result must feel intentionally art-directed and product-designed—not like a generic AI-generated admin template.

## Visual direction
Design a calm, precise, industrial-business application:
- Strong Persian typography and clear hierarchy.
- Restrained color palette with one purposeful accent color.
- Neutral surfaces and subtle borders.
- Excellent spacing and alignment.
- Clear data density without visual clutter.
- Thoughtful use of whitespace.
- Strong table and form design.
- Subtle, purposeful interaction feedback.
- Consistent iconography.
- High-quality responsive behavior.

Avoid:
- A grid of identical rounded cards for every piece of information.
- Excessive gradients, glow, glassmorphism, neon accents, and decorative blobs.
- Oversized headings that waste space.
- Random colorful icons inside circles.
- Unnecessary shadows and huge corner radii.
- Fake charts or decorative metrics with no business meaning.
- Generic dashboard templates that look generated.
- English placeholder copy or lorem ipsum.
- Decorative UI that makes routine factory tasks slower.

## Design tasks
1. Inspect the current visual system and retain useful existing components.
2. Establish design tokens for typography, spacing, surfaces, borders, colors, radii, elevation, and focus states.
3. Select a Persian-capable font already available in the project or use an appropriate existing font-loading approach. Ensure numerals and Latin currency codes render cleanly.
4. Build a coherent RTL application shell:
   - Main navigation in a layout that feels natural for Persian.
   - Clear active navigation state.
   - Page title and contextual actions.
   - Consistent content width and spacing.
   - Responsive navigation for smaller screens.
5. Establish reusable patterns for:
   - Page headers.
   - Data tables.
   - Search and filters.
   - Forms.
   - Empty states.
   - Confirmation dialogs.
   - Detail views.
   - Status indicators.
   - Alerts and notifications.
   - Financial summaries.
6. Make the dashboard visually distinct from transaction-management pages.
7. Ensure the interface is keyboard accessible and has visible focus states.

## Interaction quality
- Prefer inline editing or focused dialogs when that makes a task faster.
- Do not hide essential actions behind obscure menus.
- Destructive and irreversible actions require clear confirmation.
- Loading, success, error, and empty states must be designed—not left to browser defaults.
- Keep forms readable and avoid presenting every possible field at once.

## Deliverable
Implement the design system and application shell. Apply it to at least the dashboard and one representative data-management page before proceeding. Review screenshots or run the app at common viewport sizes and refine the design based on actual rendering.
