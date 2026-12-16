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
    "host" "string" "" "stage-1 host launcher (builtin, shen-jit, shen-wasm, or shen-scheme); default: auto-detected"
    "eval-style" "string" "sub" "how the host evaluates the shake expr (sub | positional)"
    "kernel" "string" "" "require the slice to be on this kernel (see yggdrasil kernels); the stage-1 host decides it"
    "typecheck" "bool" "false" "typecheck PROG under (tc +) on the host before shaking; failure aborts with no artifacts, success is recorded as typechecked= in the manifest"
    "prune-init" "bool" "false" "stage 4: drop toplevel (set V Lit) forms whose global nothing reads; recorded as pruned-init= in the manifest"
    "port-reads" "string" "" "space- or comma-separated list of globals read natively by the downstream runtime (for --prune-init)"
    "no-shake" "bool" "false" "emit the FULL program (every kernel defun, the eval-capable initialiser, no trimming) instead of the shaken slice; the manifest records shaken=false"]
  ["check"] -> ["usage: yggdrasil check PROG [--host ...] [--eval-style ...]" "1"
    "host" "string" "" (ygg.cat ["stage-1 host launcher (e.g. " (n->string 34) "node /p/shen.js" (n->string 34) "); default: shen-jit"])
    "eval-style" "string" "sub" "how the host evaluates the check expr (sub | positional)"]
  ["why"] -> ["usage: yggdrasil why PROG [--trace FN] [--host ...] [--eval-style ...]" "1"
    "host" "string" "" (ygg.cat ["stage-1 host launcher (e.g. " (n->string 34) "node /p/shen.js" (n->string 34) "); default: shen-jit"])
    "eval-style" "string" "sub" "how the host evaluates the why expr (sub | positional)"
    "trace" "string" "" "also print the shortest call chain from the program to this kernel function"]
  ["facts"] -> ["usage: yggdrasil facts PROG OUTDIR [--host ...] [--eval-style ...] [--port-reads ...]" "2"
    "host" "string" "" "stage-1 host launcher (builtin, shen-jit, shen-wasm, or shen-scheme); default: auto-detected"
    "eval-style" "string" "sub" "how the host evaluates the facts expr (sub | positional)"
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

\\ Validate each global name as data before it can reach intern or a driver.
(define ygg.forbidden
  _ [] -> false
  C [C | _] -> true
  C [_ | Cs] -> (ygg.forbidden C Cs))

(define ygg.symbol-tail
  "" -> true
  S -> false where (> (string->n S) 127)
  S -> false where (ygg.forbidden (string->n S)
                    [9 10 13 32 34 39 40 41 44 59 91 92 93 96 123 125])
  S -> (ygg.symbol-tail (tlstr S)))

(define ygg.invalid-global
  [] -> []
  ["" | _] -> [""]
  [X | Xs] -> (ygg.invalid-global Xs) where (ygg.symbol-tail X)
  [X | _] -> [X])

\\ A check runs on one entry file. Only one complete success record may
\\ authorize a shake. A second record (including a refusal) is ambiguous.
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
  [Name | Rest] -> (if (ygg.forbidden Name Rest) false (ygg.unique-artifacts Rest)))

(define ygg.export-users
  Lines -> (let Names (ygg.export-values "user=" Lines)
                (if (or (ygg.forbidden "" Names) (= false (ygg.unique-artifacts Names))) [] Names)))

(define ygg.export-version
  Lines -> (let Vs (ygg.export-values "kernel-version=" Lines)
                (if (ygg.forbidden "" Vs) [] Vs)))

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
  [X | Xs] Ys -> (ygg.absent Xs Ys) where (ygg.forbidden X Ys)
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
