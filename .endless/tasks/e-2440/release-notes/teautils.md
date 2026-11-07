- Fixes `go get`: `v0.5.3` required `teacolor v0.0.0`, which was never published, and replaced `go-dt` with a path on the author's machine. It now requires `teacolor v0.1.1` and `go-dt/dtx v0.2.2`, and carries no `replace` directive.
- Raises the `go` directive to `go 1.27.0`, so building it needs Go 1.27 or later.

No exported API changed.
