## Approach

**teatext's clipboard (Mike chose this over installing X11 headers on CI, or switching to Bubble Tea's terminal clipboard commands).** In `teatext/clipboard.go`, replace `golang.design/x/clipboard` with `github.com/atotto/clipboard`, already an indirect dependency through Bubble Tea's textarea: `clipboard.WriteAll` for writes and `clipboard.ReadAll` for reads. atotto needs no init, so `initClipboard` and `clipboardInitialized` go, or `initClipboard` reports whether atotto has a clipboard tool (`clipboard.Unsupported`). No exported name or signature changes. Tidy teatext and every module that requires it with `GOWORK=off`. Its doc comment says that on Linux copy and paste need one of `xclip`, `xsel` or `wl-clipboard` installed.

**Golden tests.** In each module whose tests render through teatest (teamodal, teafields, teatree), a `TestMain` sets `TERM` to one fixed value before any test runs, so the renderer writes the same bytes on every machine. Re-record teamodal's four goldens under it (`go test ./... -update`), and confirm teafields' and teatree's goldens are unchanged.

**Release notes.** In `.endless/tasks/e-2440/release.json`, teatext's notes gain a line saying it builds without cgo or X11 headers, and that on Linux copy and paste need `xclip`, `xsel` or `wl-clipboard` at run time.

**Check.** Every changed module passes `go vet`, `go test -race` and golangci-lint with `GOWORK=off` and `TERM=dumb`, and with `CGO_ENABLED=0` for teatext. On Actions, test.yml's form run for `teatext teamodal` passes.
