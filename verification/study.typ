#set page(paper: "us-letter", margin: 0.85in)
#set text(size: 11pt)
#text(size: 23pt, weight: "bold")[What keeps a Shen kernel alive?]
#parbreak()
Yggdrasil · 30 December 2026 · Experimental results on macOS arm64

= The registry observer
An application counts exported names. The original optimizer changed
278 to 78. Adding a macro-registry question changed the answer again,
to 79. The corrected optimizer retains both tables when observed. The
fresh combined probe prints “false 278” on both sides. Names are
observable even if no one calls their bodies.

= Accounting for Fibonacci
#table(columns: (1fr,auto,auto), align: (left,right,right),
  [Artifact],[Kernel bytes],[Standalone bytes],
  [Full],[339,680],[1,374,864],
  [Strict deletion-v1],[336,298],[1,367,720],
  [Lexical closure study],[329,861],[unbuilt],
  [Ordinary optimizer],[19,535],[607,096])
The ordinary transformation removes 657 definitions (254,842 bytes),
rewrites a partial-function error (175), and reduces initialization from
72,456 to 7,328 bytes. Signature actions save 43,566, lambda entries
13,280, arities 3,326, exports 2,995, macro setup 53 and sequencing
1,908. Together these account for all 320,145 bytes. Error equivalence
and metadata safety remain open.

= Why closure stalls
The strict single-occurrence rule deletes 16 definitions. Traversing
symbol mentions from boot and the applications deletes 37, including
recursive code. Boot alone retains 702 definitions. Both programs
mention the same three kernel roots and retain the same bytes. The gap
to ordinary extraction is 310,326 bytes for Fibonacci and 310,109 for
symbolic substitution. Neither reaches the proposed 50 percent threshold.

= Evidence and limits
Across two builder policies, all six strict pairs match. Of thirteen
ordinary pairs, nine succeed identically, three fail identically and one
computed call fails only after optimization. Each configuration ran in
30 fresh processes in randomized order. Fibonacci median elapsed time
was 3.83 ms full and 3.66 ms ordinary with manifest-selected support.
These include process launch and do not isolate steady execution.

HOL4 proves lookup agreement for the closed direct-call stack and a
backward liveness rule for literal writes and reads. Neither model
decodes the actual initializer. The Shen equality experiment checks
local derivations. No executable acceptance theorem connects it to
KLambda behavior. See the ledger and raw replay data for exact scope.
