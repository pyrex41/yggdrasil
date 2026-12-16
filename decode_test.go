package main

import (
	"bytes"
	"flag"
	"fmt"
	"reflect"
	"testing"
)

func diagnosticFlags(cmd string) *flag.FlagSet {
	spec := launcherCall("ygg.cli-spec", []string{cmd})
	flags := flag.NewFlagSet("yggdrasil "+cmd, flag.ContinueOnError)
	for row := spec[2:]; len(row) > 0; row = row[4:] {
		if row[1] == "bool" {
			flags.Bool(row[0], row[2] == "true", row[3])
		} else {
			flags.String(row[0], row[2], row[3])
		}
	}
	return flags
}

// Keep the legacy flag grammar as an independent migration oracle. Never
// compare two invocations of the new decoder with each other.
func TestShenDecode(t *testing.T) {
	for _, cmd := range []string{"shake", "facts", "why", "check"} {
		spec := launcherCall("ygg.cli-spec", []string{cmd})
		inputs := [][]string{{}, {"-"}, {"--", "-file"}, {"input", "out"}, {"--bad"}, {"---host=x"}, {"--=bad"}, {"--bad=abc"}, {"--help=1"}, {"--é"}, {"--help"}, {"-h"}, {"--host"}, {"--host="}, {"-host", "-name"}, {"--host=one", "-host", "two words", "file"}, {"--typecheck=false", "--typecheck=TRUE", "a", "b"}, {"--eval-style=positional", "-host", "a", "p", "o"}}
		for row := spec[2:]; len(row) > 0; row = row[4:] {
			for _, prefix := range []string{"-", "--"} {
				key := prefix + row[0]
				for _, v := range []string{"", "1", "0", "t", "f", "T", "F", "TRUE", "FALSE", "true", "false", "True", "False", "TrUe", "two words", "a=b=c", "--x", "é"} {
					inputs = append(inputs, []string{key + "=" + v, "input", "out"}, []string{key, v, "input", "out"})
				}
			}
		}
		for _, args := range inputs {
			f := diagnosticFlags(cmd)
			var errout bytes.Buffer
			f.SetOutput(&errout)
			want := []string{"ok"}
			if f.Parse(args) == nil {
				for _, name := range []string{"host", "eval-style", "kernel", "trace", "typecheck", "prune-init", "no-shake", "port-reads"} {
					v := ""
					if flag := f.Lookup(name); flag != nil {
						v = flag.Value.String()
					}
					want = append(want, v)
				}
				want = append(want, f.Args()...)
			} else {
				want = []string{"error", errout.String()}
			}
			got := launcherCall("ygg.decode", append([]string{cmd}, args...))
			if got[0] == "quote" {
				got = []string{"error", fmt.Sprintf("%s%q%s", got[1], got[2], got[3])}
			}
			if !reflect.DeepEqual(got, want) {
				t.Fatalf("%s %q got %q want %q", cmd, args, got, want)
			}
		}
	}
}

func TestPortReadSeparators(t *testing.T) {
	for _, sep := range []string{" ", ",", ", ,", "\v", "\f", "\u0085", "\u00a0", "\u2000", "\u200a", "\u2028", "\u3000"} {
		got, err := parsePortReads("a" + sep + "b")
		if err != nil || !reflect.DeepEqual(got, []string{"a", "b"}) {
			t.Errorf("%q: got %q %v", sep, got, err)
		}
	}
	for _, raw := range []string{"a\tb", "a\rb", "a\nb", "a,bé"} {
		if _, err := parsePortReads(raw); err == nil {
			t.Errorf("accepted %q", raw)
		}
	}
}
