\\ The launcher runs before the kernel has been selected. Use only
\\ KLambda primitives and local functions, with argv kept as strings.
(define ygg.cli-plan
  [] -> ["usage"]
  ["kernels" | _] -> ["kernels"]
  [Mode | Args] -> (ygg.plan-command Mode Args (ygg.cli-spec [Mode])))

(define ygg.plan-command
  Other _ [] -> ["unknown" Other]
  Mode Args [_ _ | Flags] -> [Mode | (ygg.options Args Flags [])])

\\ Usage, minimum arity, then (name, kind, default, help) for each flag.
(define ygg.cli-spec
  ["shake"] -> ["usage: yggdrasil shake PROG OUTDIR" "2"
    "eval-style" "string" "sub" "how the host evaluates the shake expr (sub | positional)"
    "host" "string" "" "stage-1 host launcher (builtin, shen-jit, shen-wasm, or shen-scheme); default: auto-detected"
    "kernel" "string" "" "require the slice to be on this kernel (see yggdrasil kernels); the stage-1 host decides it"
    "no-shake" "bool" "false" "emit the FULL program (every kernel defun, the eval-capable initialiser, no trimming) instead of the shaken slice; the manifest records shaken=false"
    "port-reads" "string" "" "space- or comma-separated list of globals read natively by the downstream runtime (for --prune-init)"
    "prune-init" "bool" "false" "stage 4: drop toplevel (set V Lit) forms whose global nothing reads; recorded as pruned-init= in the manifest"
    "typecheck" "bool" "false" "typecheck PROG under (tc +) on the host before shaking; failure aborts with no artifacts, success is recorded as typechecked= in the manifest"]
  ["check"] -> ["usage: yggdrasil check PROG [--host ...] [--eval-style ...]" "1"
    "eval-style" "string" "sub" "how the host evaluates the check expr (sub | positional)"
    "host" "string" "" (ygg.cat ["stage-1 host launcher (e.g. " (n->string 34) "node /p/shen.js" (n->string 34) "); default: shen-jit"])]
  ["why"] -> ["usage: yggdrasil why PROG [--trace FN] [--host ...] [--eval-style ...]" "1"
    "eval-style" "string" "sub" "how the host evaluates the why expr (sub | positional)"
    "host" "string" "" (ygg.cat ["stage-1 host launcher (e.g. " (n->string 34) "node /p/shen.js" (n->string 34) "); default: shen-jit"])
    "trace" "string" "" "also print the shortest call chain from the program to this kernel function"]
  ["facts"] -> ["usage: yggdrasil facts PROG OUTDIR [--host ...] [--eval-style ...] [--port-reads ...]" "2"
    "eval-style" "string" "sub" "how the host evaluates the facts expr (sub | positional)"
    "host" "string" "" "stage-1 host launcher (builtin, shen-jit, shen-wasm, or shen-scheme); default: auto-detected"
    "port-reads" "string" "" "space- or comma-separated list of globals read natively by the downstream runtime"]
  _ -> [])

(define ygg.command-steps
  ["shake" "true"] -> ["check" "shake"]
  [Mode _] -> [Mode])

(define ygg.restore
  [] Tail -> Tail
  [X | Xs] Tail -> (ygg.restore Xs [X | Tail]))

(define ygg.option-name
  "" -> ""
  X -> (ygg.option-name (tlstr X)) where (= "-" (pos X 0))
  X -> X)

(define ygg.value-option
  _ [] -> false
  Name [Name "string" _ _ | _] -> true
  Name [_ _ _ _ | Tail] -> (ygg.value-option Name Tail))

(define ygg.options
  [] _ Pos -> (ygg.restore Pos [])
  ["--" | Rest] _ Pos -> (ygg.restore Pos Rest)
  [X | Xs] Names Pos -> (ygg.options Xs Names [X | Pos])
    where (or (= X "") (or (= X "-") (if (= "-" (pos X 0)) false true)))
  [X Y | Xs] Names Pos -> [X Y | (ygg.options Xs Names Pos)]
    where (ygg.value-option (ygg.option-name X) Names)
  [X | Xs] Names Pos -> [X | (ygg.options Xs Names Pos)])

\\ Primitive-only membership for option values and global-name validation.
(define ygg.member
  _ [] -> false
  C [C | _] -> true
  C [_ | Cs] -> (ygg.member C Cs))

\\ Both launchers consume this flat list. Decode only argv data before
\\ choosing a kernel. Preserve the remaining positionals after the fields.
(define ygg.command-plan
  Args -> (ygg.command-line (ygg.cli-plan Args)))

(define ygg.command-line
  ["usage"] -> ["error" (cn "usage: yggdrasil <shake|check|why|facts|kernels> ..." (n->string 10))]
  ["unknown" Name] -> ["quote" "yggdrasil: unknown subcommand " Name (n->string 10)]
  ["kernels"] -> ["kernels"]
  [Mode | Args] -> (ygg.command-values Mode (ygg.cli-spec [Mode]) (ygg.decode [Mode | Args])))

(define ygg.command-values
  Mode [Usage Min | _] ["ok" Host Style Kernel Trace Check Prune Full Reads | Files] ->
    ["ok" Mode (ygg.missing Min Files Usage) Host Style Kernel Trace Check Prune Full Reads | Files]
  _ _ Diagnostic -> Diagnostic)

(define ygg.missing
  "1" [_ | _] _ -> ""
  "2" [_ _ | _] _ -> ""
  _ _ Usage -> Usage)

(define ygg.decode
  [Mode | Args] -> (ygg.decode-spec Mode (ygg.cli-spec [Mode]) Args))

(define ygg.decode-spec
  Mode [_ _ | Spec] Args -> (ygg.decoded Mode Spec (ygg.flags Args Spec []))
  _ [] _ -> ["error" "unsupported image arguments"])

\\ Keep the schema in help order. The only interpolation delegated to
\\ the host is quoting a rejected boolean in its diagnostic convention.
(define ygg.decoded
  _ _ [ok | Values] -> ["ok" | Values]
  Mode Spec [bad Message] ->
    ["error" (ygg.cat [Message (ygg.help Mode Spec)])]
  Mode Spec [invalid Name Value] ->
    ["quote" "invalid boolean value " Value
      (ygg.cat [" for -" Name ": parse error" (n->string 10) (ygg.help Mode Spec)])])

(define ygg.help
  Mode Spec ->
    (ygg.cat ["Usage of yggdrasil " Mode ":" (n->string 10) (ygg.help-flags Spec)]))

(define ygg.help-flags
  [] -> ""
  [Name Kind Default Help | Tail] ->
    (ygg.cat ["  -" Name (if (= Kind "string") " string" "")
              (n->string 10) "    " (n->string 9) Help
              (if (or (= Kind "bool") (= Default "")) ""
                  (ygg.cat [" (default " (n->string 34) Default (n->string 34) ")"]))
              (n->string 10) (ygg.help-flags Tail)]))

(define ygg.bad
  Reason Name -> [bad (ygg.cat [Reason Name (n->string 10)])])

(define ygg.unknown-flag
  "h" -> [bad ""]
  "help" -> [bad ""]
  Name -> (ygg.bad "flag provided but not defined: -" Name))

(define ygg.before-equals
  "" -> ""
  S -> "" where (= (pos S 0) "=")
  S -> (cn (pos S 0) (ygg.before-equals (tlstr S))))

(define ygg.flags
  [] Spec Values -> (ygg.fields Spec Values [])
  ["--" | Tail] Spec Values -> (ygg.fields Spec Values Tail)
  [X | Xs] Spec Values -> (ygg.fields Spec Values [X | Xs])
    where (or (= X "") (or (= X "-") (if (= "-" (pos X 0)) false true)))
  [X | Xs] Spec Values ->
    (let Body (tlstr X)
         Key (if (= "-" (pos Body 0)) (tlstr Body) Body)
         (if (or (= (pos Key 0) "-") (= (pos Key 0) "="))
             (ygg.bad "bad flag syntax: " X)
             (ygg.find-flag Key Xs Spec Values Spec))))

\\ Match the bounded schema names without copying a long option value.
(define ygg.find-flag
  K _ _ _ [] -> (ygg.unknown-flag (ygg.before-equals K))
  K Xs Spec Vs [K Kind _ _ | _] -> (ygg.take-flag Kind K [] Xs Spec Vs)
  K Xs Spec Vs [Name Kind _ _ | Tail] ->
    (let S (ygg.suffix Name K)
         (if (if (= S "") false (= (pos S 0) "="))
             (ygg.take-flag Kind Name [(tlstr S)] Xs Spec Vs)
             (ygg.find-flag K Xs Spec Vs Tail))))

(define ygg.take-flag
  "string" K [] [V | Rest] Spec Vs -> (ygg.flags Rest Spec [K V | Vs])
  "string" K [V] Rest Spec Vs -> (ygg.flags Rest Spec [K V | Vs])
  "bool" K [] Rest Spec Vs -> (ygg.flags Rest Spec [K "true" | Vs])
  "bool" K [V] Rest Spec Vs -> (ygg.flags Rest Spec [K "true" | Vs])
    where (ygg.member V ["1" "t" "T" "true" "True" "TRUE"])
  "bool" K [V] Rest Spec Vs -> (ygg.flags Rest Spec [K "false" | Vs])
    where (ygg.member V ["0" "f" "F" "false" "False" "FALSE"])
  "bool" K [V] _ _ _ -> [invalid K V]
  _ K _ _ _ _ -> (ygg.bad "flag needs an argument: -" K))

(define ygg.field
  Key [Key V | _] _ -> V
  Key [_ _ | Tail] Spec -> (ygg.field Key Tail Spec)
  Key [] [Key _ Default _ | _] -> Default
  Key [] [_ _ _ _ | Tail] -> (ygg.field Key [] Tail)
  _ [] [] -> "")

(define ygg.fields
  Spec Vs Args ->
    [ok (ygg.field "host" Vs Spec) (ygg.field "eval-style" Vs Spec)
     (ygg.field "kernel" Vs Spec) (ygg.field "trace" Vs Spec)
     (ygg.field "typecheck" Vs Spec) (ygg.field "prune-init" Vs Spec)
     (ygg.field "no-shake" Vs Spec) (ygg.field "port-reads" Vs Spec) | Args])

\\ Parse --port-reads before any symbol can reach intern or source generation.
\\ Tabs and line endings are errors even where ordinary whitespace separates names.
(define ygg.port-reads
  [Raw] -> (ygg.read-parts Raw "" []))

(define ygg.read-parts
  "" S Acc -> (ygg.read-result (ygg.restore (ygg.add-token S Acc) []))
  X S Acc -> (let N (string->n X)
                  (cond ((ygg.member N [9 10 13]) ["invalid"])
                        ((ygg.read-space N) (ygg.read-parts (tlstr X) "" (ygg.add-token S Acc)))
                        (true (ygg.read-parts (tlstr X) (cn S (pos X 0)) Acc)))))

(define ygg.read-space
  N -> (or (and (>= N 8192) (<= N 8202))
           (ygg.member N [11 12 32 44 133 160 5760 8232 8233 8239 8287 12288])))

(define ygg.read-result
  Names -> (let Bad (ygg.invalid-global Names)
                (if (= Bad []) ["ok" | Names] ["bad" | Bad])))

(define ygg.add-token
  "" Acc -> Acc
  S Acc -> [S | Acc])

(define ygg.symbol-tail
  "" -> true
  S -> false where (> (string->n S) 127)
  S -> false where (ygg.member (string->n S)
                    [9 10 13 32 34 39 40 41 44 59 91 92 93 96 123 125])
  S -> (ygg.symbol-tail (tlstr S)))

(define ygg.invalid-global
  [] -> []
  ["" | _] -> [""]
  [X | Xs] -> (ygg.invalid-global Xs) where (ygg.symbol-tail X)
  [X | _] -> [X])

(define ygg.marker
  ["check"] -> ["yggdrasil-check:"]
  ["shake"] -> ["yggdrasil-shake: FAIL"]
  ["why"] -> ["yggdrasil-why:"]
  ["facts"] -> ["yggdrasil-facts:"])

(define ygg.shake-hints
  [] -> ["init-order" "a toplevel form reads a global before any earlier form sets it; reorder the program (see docs/analysis-rules.md)"
         "" "the shaker refused this program; no artifacts were written"])

\\ Only one complete success record can authorize a shake.
(define ygg.check-evidence
  [Line] -> (ygg.inference-count
               (ygg.suffix "yggdrasil-check: OK files=1 inferences=" Line) false)
  _ -> [])

(define ygg.suffix
  "" S -> S
  _ "" -> ""
  P S -> (ygg.suffix (tlstr P) (tlstr S)) where (= (pos P 0) (pos S 0))
  _ _ -> "")

(define ygg.inference-count
  "" _ -> []
  S false -> (ygg.check-version (tlstr S)) where (= "?" (pos S 0))
  S Seen -> (ygg.inference-count (tlstr S) true)
    where (and (>= (string->n S) 48) (<= (string->n S) 57))
  S true -> (ygg.check-version S)
  _ _ -> [])

(define ygg.check-version
  S -> (let V (ygg.suffix " version=" S) (if (= V "") [] [V])))

\\ Assemble external driver expressions using data literals. Protect the
\\ reader's c#N; character syntax as well as embedded double quotes.
(define ygg.cat
  [] -> ""
  [S | Ss] -> (cn S (ygg.cat Ss)))

(define ygg.literal
  S -> (cn (n->string 34) (ygg.characters S "")))

(define ygg.characters
  "" Acc -> (cn Acc (n->string 34))
  S Acc -> (ygg.characters (tlstr S) (cn Acc (cn "c" "#34;"))) where (= 34 (string->n S))
  S Acc -> (ygg.characters (tlstr S) (cn Acc (cn "c" "#99;")))
    where (and (= "c" (pos S 0)) (and (if (= "" (tlstr S)) false true) (= "#" (pos S 1))))
  S Acc -> (ygg.characters (tlstr S) (cn Acc (pos S 0))))

(define ygg.intern-form
  X -> (ygg.cat ["(intern " (ygg.literal X) ")"]))

(define ygg.read-forms
  [] -> ""
  [X] -> (ygg.intern-form X)
  [X | Xs] -> (ygg.cat [(ygg.intern-form X) " " (ygg.read-forms Xs)]))

(define ygg.proof-forms
  _ "" -> ""
  Host Kernel -> (ygg.cat [" " (ygg.literal Host) " " (ygg.literal Kernel)]))

(define ygg.expression
  [Mode File Dest Full Prune Host Kernel | Reads] ->
    (let Target (if (= Mode "why-trace") (ygg.intern-form Dest) (ygg.literal Dest))
         [(ygg.cat ["(yggdrasil.dispatch [" Mode " [" (ygg.literal File) "] " Target
                    " " Full " " Prune " [" (ygg.read-forms Reads) "]"
                    (ygg.proof-forms Host Kernel) "])"])]))

\\ Souffle inputs. Empty relations still require a file.
(define ygg.fact-relations
  _ -> ["kernel" "callpos" "argpos" "datasym" "mentionsprim"
        "top" "formmentions" "formmentionsef" "rawsym" "usersym"
        "entry" "prim" "cap" "portGlobal" "initprim"
        "userintern" "userglobal" "readsIn" "reads" "writes"
        "portReads" "defwrite" "fcall" "formcalls" "formwrite"
        "succ" "defunwrite" "called" "readglobal" "readentry"
        "datadecl" "datacut" "datacutprim" "formmentionsrd"])

\\ Empty modules are valid for a file containing only resolved loads.
(define ygg.export-values
  _ [] -> []
  Prefix [Line | Rest] -> (let Value (ygg.suffix Prefix Line)
                              More (ygg.export-values Prefix Rest)
                              (if (and (= "" Value) (= false (= Prefix Line))) More [Value | More])))

(define ygg.unique-artifacts
  [] -> true
  [Name | Rest] -> (if (ygg.member Name Rest) false (ygg.unique-artifacts Rest)))

(define ygg.export-users
  Lines -> (let Names (ygg.export-values "user=" Lines)
                (if (or (ygg.member "" Names) (= false (ygg.unique-artifacts Names))) [] Names)))

(define ygg.export-version
  Lines -> (let Vs (ygg.export-values "kernel-version=" Lines)
                (if (ygg.member "" Vs) [] Vs)))

(define ygg.shake-files
  Users -> ["kernel.kl" "yggdrasil.manifest" "yggdrasil.manifest.txt" | Users])

(define ygg.fact-files
  [] -> []
  [Rel | Rest] -> [(cn Rel ".facts") | (ygg.fact-files Rest)])

(define ygg.same-length
  [] [] -> true
  [_ | Xs] [_ | Ys] -> (ygg.same-length Xs Ys)
  _ _ -> false)

(define ygg.absent
  [] _ -> []
  [X | Xs] Ys -> (ygg.absent Xs Ys) where (ygg.member X Ys)
  [X | Xs] Ys -> [X | (ygg.absent Xs Ys)])

\\ Directory entries are distinct. Check every literal name, even on
\\ filesystems that accept more than one spelling of the same path.
(define ygg.check-inventory
  Expected Files -> [] where (and (ygg.same-length Expected Files)
                                  (= [] (ygg.absent Files Expected)))
  _ _ -> ["unexpected export inventory"])

(define ygg.previous-only
  Lines New -> (let Old (ygg.export-users Lines)
                    (if (= Old []) ["invalid previous export inventory, use a fresh directory"]
                        ["ok" | (ygg.absent Old New)])))

\\ Filesystem callbacks accept [operation name] and return "" or a diagnostic.
\\ Record completed moves only. Recovery must continue after any failed undo.
(define ygg.merge-errors
  "" Message -> Message
  Message "" -> Message
  A B -> (cn A (cn (n->string 10) B)))

(define ygg.export-each
  _ [] _ -> ""
  Op [Name | Rest] IO ->
    (let Result (IO [Op Name])
         (ygg.merge-errors Result (ygg.export-each Op Rest IO))))

(define ygg.undo-export
  Cause Placed Saved IO ->
    (let Removed (ygg.export-each "remove" Placed IO)
         Restored (ygg.export-each "restore" Saved IO)
         Closed (IO ["close" ""])
         (ygg.merge-errors Cause
           (ygg.merge-errors Removed (ygg.merge-errors Restored Closed)))))

(define ygg.place-export
  [] _ Saved IO ->
    (let Clean (ygg.export-each "discard" Saved IO)
         (ygg.merge-errors Clean (IO ["close" ""])))
  [Name | Rest] Placed Saved IO ->
    (let Result (IO ["place" Name])
         (if (= Result "") (ygg.place-export Rest [Name | Placed] Saved IO)
             (ygg.undo-export Result Placed Saved IO))))

(define ygg.save-export
  [] Names Saved IO -> (ygg.place-export Names [] Saved IO)
  [Name | Rest] Names Saved IO ->
    (let Result (IO ["save" Name])
         (if (= Result "") (ygg.save-export Rest Names [Name | Saved] IO)
             (ygg.undo-export Result [] Saved IO))))

\\ Evaluate candidates lazily. Only an explicit option can select an
\\ unavailable command (its diagnostic comes from launching the process).
(define ygg.host-env
  -> ["YGGDRASIL_HOST" "BIFROST_SHEN_JIT"])

(define ygg.select-host
  Option Fallback IO ->
    (ygg.try-hosts [["explicit" Option] | (ygg.host-probes (ygg.host-env))] Fallback IO))

(define ygg.host-probes
  [Name | Rest] -> [["env" Name] | (ygg.host-probes Rest)]
  [] -> [["file" "../shen-jit/build/shen-jit"]
         ["file" "../shen-scheme/_build/bin/shen-scheme"]
         ["wasm" "../shen-wasm/scripts/shen-wasm-cli.mjs"]
         ["path" "shen-jit"] ["path" "shen-wasm"] ["path" "shen-scheme"]])

(define ygg.try-hosts
  [] Fallback _ -> Fallback
  [["wasm" Name] | Rest] Fallback IO ->
    (let Wasm (IO ["file-exact" Name])
         Args (if (= Wasm []) [] (ygg.wasm-host Wasm (IO ["path" "node"]) IO))
         (if (= Args []) (ygg.try-hosts Rest Fallback IO) Args))
  [Probe | Rest] Fallback IO ->
    (let Args (ygg.host-probe Probe IO)
         (if (= Args []) (ygg.try-hosts Rest Fallback IO) Args)))

(define ygg.host-probe
  ["explicit" Raw] IO -> (ygg.host-command Raw true IO)
  ["env" Name] IO -> (ygg.host-command (hd (IO ["env" Name])) false IO)
  Probe IO -> (IO Probe))

\\ A complete filename takes precedence over whitespace-separated arguments.
(define ygg.host-command
  "builtin" _ _ -> ["builtin"]
  "" _ _ -> []
  Raw Explicit IO ->
    (let Parts (IO ["fields" Raw])
         (if (= Parts []) []
             (let Whole (IO ["exists" Raw])
                  (ygg.resolve-host (if (= Whole []) Parts Whole) Explicit IO)))))

(define ygg.resolve-host
  [Bin | Args] Explicit IO ->
    (let Hit (IO ["resolve" Bin])
         (if (= Hit []) (if Explicit [Bin | Args] []) [(hd Hit) | Args])))

(define ygg.wasm-host
  _ [] _ -> []
  [Script] [Node] IO ->
    (let Local (IO ["regular" "../shen-wasm/node_modules/tsx/dist/cli.mjs"])
         Launcher (if (= Local []) (IO ["path" "tsx"]) [Node | Local])
         (ygg.wasm-args Launcher Script)))

(define ygg.wasm-args
  [] _ -> []
  [Node Local] Script -> [Node Local "--stack-size=4000" Script]
  [Tsx] Script -> [Tsx "--stack-size=4000" Script])

(define ygg.host-plan
  ["positional" Expr] -> ["driver" (ygg.cat ["(load " (n->string 34) "yggdrasil.shen" (n->string 34) ")" (n->string 10) Expr (n->string 10)])]
  [_ Expr] -> ["eval" "-q" "-l" "yggdrasil.shen" "-e" Expr])