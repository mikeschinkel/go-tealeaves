Rebuild tealayout so a layout is data in, data out, and every widget stays a value in its owner's model. The owner is the Bubble Tea model that holds the widgets.

**The value API.** In tealayout, generic over a comparable pane key K:

- `Layout[K]`: a plain value tree of rows and columns. Each node carries a Dimension (Fixed, Fit, Flex), min and max size, gap, alignment, optional, visible, focusable, a border style or frameless, and, on a leaf, its pane key. It is built with value-returning `With…` methods and has no pointers, parent links or caches.
- `Resolve[K](layout, width, height, hinters map[K]SizeHinter) (map[K]Rect, error)`: walks the layout and calls the existing solver in resolve.go. Fit leaves read their size from the hinter. Each Rect is the content area inside the pane's border.
- `Render[K](layout, rects, contents map[K]string, focused K) string`: draws borders, using the focused colour on the focused pane, and joins the content strings. It caches nothing.
- `NextFocus` / `PrevFocus[K](layout, current) K`: walk the visible, focusable panes in order.
- Resize helpers return new flex weights for a pane, by delta or by cells, for the owner to store in its own fields.

**The owner's pattern**, documented in doc.go and shown in the examples: `m.layout() Layout[K]` builds the layout from model fields. A `relayout()` at the end of every Update calls Resolve and then `m.x = m.x.WithSize(r.Width, r.Height)` for each widget. View calls Render with each widget's content.

**Removed:** Element, NewElement, SetSizer, Focusable, Styler, Pane, the old pointer-based Layout (its name passes to the value Layout[K]), PaneLayout, FocusManager, VisibilityRotator and every MarkDirty. ContentProvider goes too, since the owner passes strings. SizeHinter stays, read-only.

**Reshaped:** TreeContentLayout and MultiPaneLayout become functions that return a Layout[K] for those common shapes, not objects with state. StackLayoutModel becomes a value type with value receivers only.

**Widgets (Q3 B):** rename SetSize to WithSize on teatree TreeModel, teadiff SplitDiffModel, teamodal's Confirm, Choice, Progress, List and MultiSelect models, teaguide GuideModel, teahelp HelpVisorModel, teastatus StatusBarModel and teacrumbs BreadcrumbsModel. teapane's PlainPane and StyledPane become value types with WithSize and WithFocus. Any widget that had in-place Focus/Blur gains a value-returning `WithFocus(bool)`.

**Docs and examples:** rewrite tealayout/examples and the site's layout-engine and pane-widgets examples and pages for the new API, and update every go-tealeaves test that used the removed types.

**Release:** tag v0.6.0, with release notes that state the break and show the before and after of the owner pattern.
