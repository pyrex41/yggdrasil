# Isolated baseline, 30 December 2026

Revision `d843bbf81c88ec3239d980a7fe43fda3ad0ec82f` with the local
modifications in tracked.txt. The binary Git diff SHA-256 was
`f59fbf6bb43c1022a4fec7a82710b8068910df16fb9fd0aa4d0d3ef31954043d`.
The 604-file baseline.sha256 preserves the original Git inventory order,
including the untracked research. Excluding verification/preservation/
gives 592 entries and SHA-256
`d4fc7fe1447352e5b31884def5103fe324605fba0fd1a323c48c3d9ad6b45c69`.
The other twelve entries include the manifest and its eleven files.

The isolated copy ran with Go 1.27.0, Python 3.15.2, Typst 0.15.1,
K14 Holmake SHA-256
`0b193719d7dcb03119aa6c2ad330e1c8fab54ed8838e33a124d435ee85814321`
and 43.9 Shen/JIT 0.24 SHA-256
`b45b6ae810813d9d44cc30d796fc847defb2ad1244b4a680c3e38629a9efdfea`.
The ten selected builder sources are inventoried in ../foundations/port.json.
Darwin time -l reported the following elapsed seconds and peak resident bytes.
All four commands returned zero.

| Check | Seconds | Bytes |
|---|---:|---:|
| foundations/clean.py with experiment | 74.19 | 1349140480 |
| make research-check | 0.21 | 36356096 |
| go test -count=1 -timeout 10m ./... | 16.89 | 131760128 |
| make -C verification/preservation check | 15.31 | 338624512 |

The frozen conclusions and premises are in ../ledger.md and
../preservation/README.md. All end-to-end judgments remain UNKNOWN.

The untracked generated dump repomix-output.xml changed after capture.
It is present in the historical snapshot and excluded from the executable
reconstruction. No frozen evidence inventory depends on it. The archived
tarball SHA-256 is
`db92b3a5b59ff2d0b814bb63bfa15c6e86210ad69372491bbfe3e2ed923cac99`.

The published handoff and XML copy use a portable home path. The original handoff digest remains in the historical inventory. Reconstruction uses the portable copy pinned in extensions.sha256.
