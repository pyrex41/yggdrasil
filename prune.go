package main

// Stage 4 of docs/analysis-rules.md: dead-initialisation pruning.
//
// When --prune-init is enabled, the shaker drops toplevel `(set V Lit)` forms
// whose global is not read by any reachable function or listed in
// --port-reads (globals a downstream runtime reads natively).

import (
	"fmt"
	"strings"
)

// wrapShakeExpr wraps the shake/facts Shen expression with stage-4 pruning
// settings when --prune-init or --port-reads is specified.
func wrapShakeExpr(expr string, o shakeOpts) (string, error) {
	if !o.pruneInit && len(o.portReads) == 0 {
		return expr, nil
	}
	// Shen symbols self-evaluate, so [a b c] is a literal symbol list.
	set := fmt.Sprintf(`(set ygg.*port-reads* [%s])`, strings.Join(o.portReads, " "))
	return fmt.Sprintf(`(do (set ygg.*prune-init* %t) (do %s %s))`, o.pruneInit, set, expr), nil
}
