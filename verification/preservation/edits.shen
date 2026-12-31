\\ Build ordered byte edits from the pinned full artifact. Offsets are
\\ half-open. Each dropped do also removes one final closing parenthesis.
(define yp.omit
  [s _ _ [[a _ _ "shen.set-lambda-form-entry"]
          [s _ _ [[a _ _ "cons"] [a _ _ K] _]]]] Keys ->
    (not (element? K Keys))
  _ _ -> false)

(define yp.plan
  [s A _ [[a _ _ "do"] [s _ _ [[a _ _ "set"] [a _ _ "*macros*"] [s L R _]]] Tail]] Keys N End ->
    [[L R [40 41]] | (yp.plan Tail Keys N End)]
  [s A _ [[a _ _ "do"] Term Tail]] Keys N End ->
    [[A (hd (tl Tail)) []] | (yp.plan Tail Keys (+ N 1) End)]
      where (yp.omit Term Keys)
  [s _ _ [[a _ _ "do"] _ Tail]] Keys N End -> (yp.plan Tail Keys N End)
  _ _ N End -> [[(- End N) End []]])

(define yp.init
  [[s _ _ [[a _ _ "defun"] [a _ _ "shen.initialise"] [s _ _ []] Body]] | _] Keys ->
    (yp.plan Body Keys 0 (hd (tl (tl Body))))
  [_ | T] Keys -> (yp.init T Keys)
  [] _ -> (simple-error "missing initializer"))

(define yp.check
  [] _ [B B] -> boot-edits
  [[A Z Replacement] | T] Pos [B R] ->
    (let Pair (yo.equal (- A Pos) B R)
         Matched (yo.equal (length Replacement) Replacement (hd (tl Pair)))
         (yp.check T Z [(yo.skip (- Z A) (hd Pair)) (hd (tl Matched))]))
      where (and (<= Pos A) (<= A Z))
  _ _ _ -> (simple-error "invalid boot edit"))

(define yp.keys
  App -> (append ["shen.tuple" "shen.pvar" "shen.dictionary" "arity" "assoc"
                  "boolean?" "bound?" "concat" "do" "element?" "empty?" "explode"
                  "fn" "gensym" "get" "=" "hash" "hdstr" "integer?" "length"
                  "map" "not" "prolog-memory" "pr" "put" "reverse" "symbol?" "vector?" "@s"]
                 (if (= App fib) ["+" "-" "cn"]
                     (if (= App symbolic) ["and" "cons" "cons?" "hd" "simple-error" "tl"]
                         (simple-error "unsupported application")))))

(define yp.files
  App -> (let B (read-file-as-bytelist "full")
              M (read-file-as-bytelist "middle")
              R (read-file-as-bytelist "reduced")
              W (read-file-as-bytelist "witness")
              Plan (yp.init (yb2.parse B [10 10]) (yp.keys App))
              (do (yp.check Plan 0 [B M]) (yo.replay M R W))))
