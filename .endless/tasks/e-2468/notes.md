2026-11-07, from E-2440 ("Make every go-tealeaves module installable from its tags"):
E-2440 did most of this task. It changed `cmd/tlcli`'s module path to
`github.com/mikeschinkel/go-tealeaves/cmd/tlcli`, removed every `replace` from
the publishable modules (each `tea*` module and `cmd/tlcli`), and made every
go.mod tidy with `GOWORK=off`. Example modules keep `replace` lines by design
(ED-1643). E-2440 did not touch the root `v0.1.0`–`v0.5.2` tags, which name a
root module that doesn't exist, so that is the one question left here.
