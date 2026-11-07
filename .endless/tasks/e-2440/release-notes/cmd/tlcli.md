- Fixes `go install github.com/mikeschinkel/go-tealeaves/cmd/tlcli@latest`: the module path becomes `github.com/mikeschinkel/go-tealeaves/cmd/tlcli` to match its `cmd/tlcli/` tags. `v0.1.0` declared `github.com/mikeschinkel/go-tealeaves/tlcli`, so Go refused to install it.
- Raises `golang.org/x/tools` to `v0.52.0`, so `tlcli models` works under Go 1.27.
- Replaces the deprecated `parser.ParseDir` and `ast.Package` in `tlcli exports` with per-file parsing and `doc.NewFromFiles`; its output is unchanged.
- Reports a failed table write in `tlcli models` instead of ignoring it.
- Raises the `go` directive to `go 1.27.0`, so building it needs Go 1.27 or later.

tlcli is a development tool for this repo; it exports no API.
