- Fixes `go get`: `v0.7.0` required `go-dt v0.7.0` and `teautils v0.0.0`, neither of which was ever published. It now requires `go-dt v0.6.1` and `teautils v0.5.4`, and carries no `replace` directive.
- Raises the `go` directive to `go 1.27.0`, so building it needs Go 1.27 or later.

No exported API changed.
