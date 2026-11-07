- Fixes `go get`: `v0.1.2` required `go-diffutils v0.0.0`, which was never published, and replaced its dependencies with local paths. It now requires `go-diffutils v0.1.0` and `teautils v0.5.4`, and carries no `replace` directive.
- Raises the `go` directive to `go 1.27.0`, so building it needs Go 1.27 or later.

No exported API changed.
