# Lambda registration preservation

`registrationsScript.sml` is an abstract HOL4 model for the lambda
table used by the preservation checker. It models ordered first-key updates,
closure payloads, aliases and lookup filtering. `registration_lookup_frame`
proves that dropping keys outside the retained observation set preserves every
retained lookup. Alias resolution refuses missing targets and cycles.

Run the focused audit with `make -C verification/registrations check` and an
absolute K14 `HOLMAKE` path. The theory intentionally does not claim that a
particular key is unreachable. That application-specific obligation belongs to
the operational reachability proof.
