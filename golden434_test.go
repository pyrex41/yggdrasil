//go:build golden434

package main

// Backwards compatibility, held to bytes: on a 43.4 host this shaker writes what
// v0.2.2, the last release whose only kernel was 43.4, wrote.  Run with
//
//	YGGDRASIL_HOST=<Shen/JIT 0.5> go test -tags golden434 -run TestGolden434 .
//
// A build tag, not a skip: without a 43.4 host there is nothing to pass.

import (
	"crypto/sha256"
	"encoding/hex"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestGolden434MatchesV022(t *testing.T) {
	host := defaultHost()
	if host == nil {
		t.Fatal("golden434 needs a Shen 43.4 host in $YGGDRASIL_HOST")
	}
	list, err := os.ReadFile("testdata/shake-43.4-v0.2.2.sha256")
	if err != nil {
		t.Fatal(err)
	}
	dirs := map[string]string{}
	for _, line := range strings.Split(strings.TrimSpace(string(list)), "\n") {
		f := strings.Fields(line)
		fixture, file, want := f[0], f[1], f[2]
		dir, ok := dirs[fixture]
		if !ok {
			dir = t.TempDir()
			if _, err := shake("tests/"+fixture+".shen", dir, host, "sub", true); err != nil {
				t.Fatal(err)
			}
			if err := requireKernel(dir, "43.4"); err != nil {
				t.Fatal(err)
			}
			dirs[fixture] = dir
		}
		b, err := os.ReadFile(filepath.Join(dir, file))
		if err != nil {
			t.Fatal(err)
		}
		sum := sha256.Sum256(b)
		if got := hex.EncodeToString(sum[:]); got != want {
			t.Errorf("%s/%s: %s, v0.2.2 wrote %s", fixture, file, got, want)
		}
	}
}
