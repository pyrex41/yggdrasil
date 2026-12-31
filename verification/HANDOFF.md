# Yggdrasil verification handoff · 30 December 2026

Continue [T01–T18](T01-T18.md) through actual end-to-end preservation, native replay and independent qualification. Work in ~/projects/yggdrasil. Base d843bbf81c88ec3239d980a7fe43fda3ad0ec82f plus extensive uncommitted and untracked sources. A checkout of HEAD alone loses the work. Preserve the working tree and frozen evidence. No push, release, publication or change to ordinary CLI or v1 acceptance.

Read [candidate results](foundations/CANDIDATES.md), [proof boundaries](foundations/EVIDENCE.md), [replay guide](foundations/README.md), [ledger](ledger.md) and [plan](PLAN.md). The frozen ledger predates the supplements. **All 18 end-to-end judgments remain UNKNOWN.**

## Reproduce first

The following paths existed at handoff. The temporary builder can expire. If missing, rebuild 0.24 and prepare the lowering tools using [the boot guide](boot/README.md) and [research procedure](../research/README.md).

```sh
cd ~/projects/yggdrasil
export PREPARED_JIT_024="$TMPDIR/tmp.MiiogvWBHc/jit"
export YGGDRASIL_HOST="$PREPARED_JIT_024/build/shen-jit"
export HOLMAKE="$HOME/projects/buri-atlas-bridge/.tools/hol4-k14/bin/Holmake"
"$YGGDRASIL_HOST" --version
shasum -a 256 -c research/current.sha256 verification/next-evidence.sha256
(cd verification/foundations && shasum -a 256 -c SHA256SUMS)
python3 -B verification/foundations/clean.py
make research-check
go test -count=1 -timeout 10m ./...
```

Last clean replay matched the 84-launch record. Go tests, 780 substitutions and 525 frozen checks passed. clean.py copies only inventoried files. Include new dependencies in the foundations inventory and review intentional digest changes before rerunning. Do not rewrite historical manifests.

## Proof boundary and next work

1. Both experimental kernels beat the 169,840-byte ceiling at 152,609 and 152,826 bytes. Keep signatures, exports, arity tables and original error handling. The transformation first clears macros and filters lambda registrations, then deletes 413 definitions. Shen and K14 replay deletion only from the edited intermediate. They must reject a deletion-only claim from the original kernel.
2. Start with foundations/metadataScript.sml, boot_paths.py and candidate.py. Prove preservation through the ordered boot edits for continuations whose permitted observations agree. Derive those restrictions from reachable execution, including aliases, dictionary counts, delayed calls, reentry and error handlers. The original registers 183 entries for 173 keys. Preserve order and duplicates. The appended metadata probes distinguish the images. Keep them as falsifiers. Never assume the restrictions to close T08.
3. Connect the 67-definition conditional boot graph to the operational machine. Discharge deferred lambdas, vector guard, four error branches and hashkey callback assumptions. Resolve 15 computed sites per candidate. The marked printer is diagnostic only. The original application and boot require linked semantics. The port inventory checks 31 name/arity pairs, with native behavior still to prove.
4. Carry through T01–T03 and T09–T18. The restricted models, fixed fixtures, private staging and independent K14 checks do not prove full decoding, actual OS handoff, native proof replay, executable refinement or end-to-end preservation. Keep Shen standalone, K14 independent and unsupported inputs refused. Preserve the negative controls and complete the measurement, paper, manual and package gates from the plan.
