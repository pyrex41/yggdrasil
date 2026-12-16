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
