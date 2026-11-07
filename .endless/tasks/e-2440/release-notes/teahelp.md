- Fixes `go get`: `v0.2.3` required `teautils v0.0.0`, which was never published, and replaced it and `go-dt` with local paths. It now requires `teautils v0.5.4` and carries no `replace` directive.
- Raises the `go` directive to `go 1.27.0`, so building it needs Go 1.27 or later.

No exported API changed.
