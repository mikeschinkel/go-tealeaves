- Requires `teautils v0.5.4` (was `v0.2.0`), so it builds against the same `teautils` as the other components.
- Raises the `go` directive to `go 1.27.0`, so building it needs Go 1.27 or later.
- Writes filter values with `fmt.Fprint` instead of `WriteString(fmt.Sprint(...))` (lint fix; behavior unchanged).

No exported API changed.
