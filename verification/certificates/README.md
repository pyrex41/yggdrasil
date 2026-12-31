# Experimental structural derivation

The CLI pins the local application, profile, original, intermediate, reduced
and bitmap. It bounds each private input at 400000 bytes. The certificate
is exactly 750 bytes. Decimal bytes 89 71 2 identify YG version 2, followed by
application 1 (fib) or 2 (symbolic). Rule 1 references original 0 and
reconstructs the boot edit plan. Rule 2 references the edited intermediate 1
and uses the 739 trailing K/D bytes. The only allowed conclusion is rule 3
with references 1 and 2. All other sequences fail. The final result is
ordered-deletion. This format has no semantic proof rule or acceptance path.
The separate profile file is checked by Go before invocation. Invoking Shen
directly does not enforce the Go admission checks.
