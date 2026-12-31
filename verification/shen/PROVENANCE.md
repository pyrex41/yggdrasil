# Equality experiment

ANVIL commit 5cf75e1b63fc7409ce39cef3eb884335cee2f794,
tools/hol-kernel.shen blob 57eedb63fdce8ba4f68ef65658625005e9be8c0f.
Adapted portions copyright 2026 Bruno Deferrari. Include the accompanying
[notice and disclaimer](LICENSE) with source and binary redistributions.
No code here is linked into the ordinary CLI.

From the 1,885-line reference, lines 12–24, 29–37 and 100–137 supply
assoc-pair, some?, filter-list, union-list, remove-item, fvars, fvars-list,
fresh-name, subst-range-fvars and subst-term for capture-avoiding beta.
Lines 162–183 supply alpha-lookup, alpha-eq-env? and alpha-eq? for exact
capture and congruence conclusions. Renamed hol to yh. Local type-of and
range replace lines 77–88 and restrict types to bool, ind and binary fun.
Constant cases in helpers are unreachable through the checked grammar.

Local change to substitution

When renaming a binder, exclude the remaining substitution keys as well as
free variables of the body and replacement terms. The regression checks both
projections for a collision involving x and x_p.

Congruence uses beta and reflexivity. The abstracted identity test adds
transitivity and abstraction. Equations have empty context. No assumption,
equality elimination, deduction, general term or type instantiation,
definition, induction, axiom, reset or theorem import instruction exists.
References count backwards from zero in a fresh immutable list.
Shen globals remain accessible to trusted test code. No external proof
file interface is exposed.

Trusted source is 25 definitions, 141 lines, 4,477 bytes. SHA-256 for
kernel.shen is c262a0167cd74f2ef8c4cb36a86102af2c5f41787b93285984218e507ff640f3.
Run make equality-test with a pinned YGGDRASIL_HOST.
