# Settings Wide Grouped Design QA

## Target

- Selected direction: option 2, “wide grouped preferences”
- Reference: `/Users/iridescent/.codex/generated_images/019fad90-e72f-7692-afd5-b40d77c9340a/call_QRuwHj3nKqYgm50x4ieVPum8.png`
- Implementation state: dark appearance, General tab, Simplified Chinese
- Comparison: `docs/audit/evidence/SETTINGS-WIDE-GROUPED-POLISH-2026-07-31/reference-vs-implementation.png`
- Consistency polish evidence: `docs/audit/evidence/SETTINGS-CONSISTENCY-POLISH-2026-07-31/`

## Visual checks

- The native three-tab toolbar remains the primary navigation.
- Section labels, grouped surfaces, row separators, and corner radii use one shared treatment.
- Labels and descriptions form a stable leading axis; controls and actions form a stable trailing axis.
- General, Library, and Viewing use the same content width, spacing rhythm, and control alignment.
- The reset action is separated into a footer and retains destructive emphasis.
- Thumbnail controls no longer compete with a miniature preview that was too small to communicate useful state.
- Group surfaces use a subtle adaptive lift instead of a heavy opaque well.
- Group headings are inset to the native grouped-form axis; separators are inset equally on both sides.
- Long data paths use a compact readable display while preserving the full path in Help and text selection.
- Scroll bounce is disabled when page content already fits the fixed settings window.
- No clipped controls, unexpected horizontal compression, or page-specific window resizing was observed.
- Library maintenance actions now use the same title, description, and trailing-control hierarchy as General and Viewing rows.
- Single-purpose Library maintenance cards keep their titles inside the surface, avoiding redundant section headings while preserving the shared leading and trailing axes.
- Native control widths remain content-driven; consistency comes from alignment, spacing, and hierarchy rather than forcing unrelated controls to the same width.

## Functional checks

- All existing settings accessibility identifiers remain available except the removed decorative thumbnail preview identifier.
- Tab switching preserves a fixed window frame.
- Settings presentation policy tests pass.
- Debug build and local launch verification pass.
- The final three-tab visual pass and reference/implementation comparison show no hierarchy or alignment regression.

final result: passed
