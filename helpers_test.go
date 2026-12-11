package main

import (
	"os"
	"slices"
	"strings"
)

// kernelDefuns extracts the name of every top-level `(defun NAME ...)` in a
// shaken kernel.kl file.
func kernelDefuns(path string) ([]string, error) {
	b, err := os.ReadFile(path)
	if err != nil {
		return nil, err
	}
	var out []string
	for _, line := range strings.Split(string(b), "\n") {
		if rest, ok := strings.CutPrefix(strings.TrimSpace(line), "(defun "); ok {
			if fields := strings.Fields(rest); len(fields) > 0 && fields[0] != "shen.initialise" {
				out = append(out, fields[0])
			}
		}
	}
	return out, nil
}

func equalStrings(a, b []string) bool {
	return slices.Equal(a, b)
}

func sortedKeys[V any](m map[string]V) []string {
	out := make([]string, 0, len(m))
	for k := range m {
		out = append(out, k)
	}
	slices.Sort(out)
	return out
}
