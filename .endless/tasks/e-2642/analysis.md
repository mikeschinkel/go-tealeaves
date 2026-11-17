Mike's answers on 2026-11-16:

- Q1 B: the layout stops sizing widgets. It reports each pane's rectangle and the owner (the Bubble Tea model holding the layout and the widgets) applies `widget = widget.WithSize(w, h)` to its own fields, so every WithSize call is one the owner makes on a value it holds. Rejected: keeping a resized copy inside the layout and syncing it both ways (two homes for one widget), and a WithSizer beside SetSizer (two interfaces, and value widgets still need syncing).
- Q2 yes: Focusable's in-place Focus and Blur go too; focus is a pane id in the owner's model.
- Q3 B: go-tealeaves' value widgets that return a resized copy (teatree TreeModel, teadiff SplitDiffModel, the five teamodal models, teaguide, teahelp, teastatus, teacrumbs) rename SetSize to WithSize; StackLayoutModel and teapane's PlainPane and StyledPane become value types with value receivers only.
- Q4 A: redesign tealayout for The Elm Architecture rather than only swapping the sizing interface, since the change already rewrites Element, Pane and TreeContentLayout, and only gomion imports tealayout.
- Q5 A: the owner re-resolves and resizes at the end of every Update, in one relayout step, because Fit sizes depend on content and any message can change content; the solver is arithmetic, and nothing measured says this costs anything.
- Q6 A: the layout description is a value the owner builds from its own fields each time (`layoutSpec(m)`), so visibility, pane weights and the visible-combination index are model fields and nothing about the layout can drift from the model. VisibilityRotator becomes an int in the model.
- Q7 B: Resolve reads Fit sizes from the owner's widget values through SizeHinter; reading a value is TEA-safe, holding and mutating one was the fault.
- Q8 A: the layout draws pane borders and the focus highlight from a per-pane border style in the description plus the focused pane id, and widgets are sized to the area inside the border; a self-framed widget's pane is declared frameless. Styler and most adapters go away.
- Q9 B: panes are keyed by an owner-defined comparable type (e.g. `type pane int` with constants), so Spec, Resolve and Render are generic over the key and a misspelled pane fails to compile.

Decided without asking and shown to Mike: the solver in resolve.go is kept unchanged; Render does no caching; hard break with no deprecated aliases, released as v0.6.0, because gomion and go-tealeaves change in step; the site examples and teapane tests are updated in the same change.
