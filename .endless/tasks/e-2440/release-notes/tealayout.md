- Fixes `go get`: `v0.2.1` required `teacrumbs v0.0.0`, which was never published, through a `replace`. It now requires `teacrumbs v0.2.3` and carries no `replace` directive.
- Raises the `go` directive to `go 1.27.0`, so building it needs Go 1.27 or later.

No exported API changed.
