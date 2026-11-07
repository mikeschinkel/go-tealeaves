- Raises the `go` directive to `go 1.27.0`, so building it needs Go 1.27 or later.
- Adds the `/go.mod` hashes its `go.sum` lacked, as `go mod tidy` now writes them.

No exported API changed.
