\\ The launcher runs before the kernel has been selected. Use only
\\ KLambda primitives and local functions, with argv kept as strings.
(define ygg.cli-plan
  [] -> ["usage"]
  ["kernels" | _] -> ["kernels"]
  ["shake" | Args] -> ["shake" | (ygg.options Args ["kernel" "port-reads"] [])]
  ["check" | Args] -> ["check" | (ygg.options Args [] [])]
  ["why" | Args] -> ["why" | (ygg.options Args ["trace"] [])]
  ["facts" | Args] -> ["facts" | (ygg.options Args ["port-reads"] [])]
  [Other | _] -> ["unknown" Other])

(define ygg.restore
  [] Tail -> Tail
  [X | Xs] Tail -> (ygg.restore Xs [X | Tail]))

(define ygg.option-name
  "" -> ""
  X -> (ygg.option-name (tlstr X)) where (= "-" (pos X 0))
  X -> X)

(define ygg.value-option
  "host" _ -> true
  "eval-style" _ -> true
  _ [] -> false
  X [X | _] -> true
  X [_ | Xs] -> (ygg.value-option X Xs))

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
                              (if (= "" Value) More [Value | More])))

(define ygg.unique-artifacts
  [] -> true
  [Name | Rest] -> (if (ygg.forbidden Name Rest) false (ygg.unique-artifacts Rest)))

(define ygg.export-users
  Lines -> (let Names (ygg.export-values "user=" Lines)
                (if (ygg.unique-artifacts Names) Names [])))

(define ygg.export-version
  Lines -> (ygg.export-values "kernel-version=" Lines))
