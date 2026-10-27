// modzip writes a GOPROXY file-tree entry for one module version, zipped
// from a git revision exactly as the module proxy would.
package main

import (
	"encoding/json"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"time"

	"golang.org/x/mod/module"
	"golang.org/x/mod/zip"
)

func main() {
	if len(os.Args) != 7 {
		fmt.Fprintln(os.Stderr, "usage: modzip proxyDir repoRoot rev subdir modPath version")
		os.Exit(2)
	}
	proxy, repo, rev, subdir, path, ver := os.Args[1], os.Args[2], os.Args[3], os.Args[4], os.Args[5], os.Args[6]
	m := module.Version{Path: path, Version: ver}
	ep, err := module.EscapePath(path)
	check(err)
	dir := filepath.Join(proxy, ep, "@v")
	check(os.MkdirAll(dir, 0o755))
	f, err := os.Create(filepath.Join(dir, ver+".zip"))
	check(err)
	check(zip.CreateFromVCS(f, m, repo, rev, subdir))
	check(f.Close())
	gomod, err := exec.Command("git", "-C", repo, "show", rev+":"+subdir+"/go.mod").Output()
	check(err)
	check(os.WriteFile(filepath.Join(dir, ver+".mod"), gomod, 0o644))
	info, _ := json.Marshal(map[string]any{"Version": ver, "Time": time.Now().UTC()})
	check(os.WriteFile(filepath.Join(dir, ver+".info"), info, 0o644))
	lf, err := os.OpenFile(filepath.Join(dir, "list"), os.O_APPEND|os.O_CREATE|os.O_WRONLY, 0o644)
	check(err)
	fmt.Fprintln(lf, ver)
	check(lf.Close())
}

func check(err error) {
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
