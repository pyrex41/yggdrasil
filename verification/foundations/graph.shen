\\ Application-only graph. External calls are obligations, never trusted
\\ as pure or callback free. Inputs are canonical, independently pinned KL.
(define ygc.edges
  [a _ _ _] Acc -> Acc
  [q _ _] Acc -> Acc
  [s _ _ []] Acc -> Acc
  [s _ _ [[a _ _ "cond"] | Clauses]] Acc -> (ygc.clauses Clauses Acc)
  [s _ _ [[a _ _ Op] | Args]] Acc ->
    (ygc.args Args (ygc.head Op (length Args) Acc))
  _ _ -> (simple-error "computed operator"))

(define ygc.args
  [] Acc -> Acc
  [A | T] Acc -> (ygc.args T (ygc.edges A Acc)))

(define ygc.clauses
  [] Acc -> Acc
  [[s _ _ [Test Result]] | T] Acc ->
    (ygc.clauses T (ygc.edges Test (ygc.edges Result Acc)))
  _ _ -> (simple-error "invalid cond clause"))

(define ygc.head
  Op N Acc -> Acc where (element? [Op N] [["if" 3] ["trap-error" 2] ["and" 2]
                        ["or" 2] ["lambda" 2] ["do" 2] ["let" 3] ["freeze" 1]])
  Op _ _ -> (simple-error "bound operator")
    where (and (>= (string->n Op) 65) (<= (string->n Op) 90))
  Op N Acc -> [[Op N] | Acc])

(define ygc.index
  [] Seen Rows -> Rows
  [[s _ _ [[a _ _ "defun"] [a _ _ F] [s _ _ Params] Body]] | T] Seen Rows ->
    (ygc.index T [F | Seen] [[F (length Params) Body] | Rows])
      where (not (element? F Seen))
  _ _ _ -> (simple-error "malformed or duplicate definition"))

(define ygc.find
  _ [] -> external
  [F N] [[F N B] | _] -> B
  [F _] [[F _ _] | _] -> (simple-error "arity mismatch")
  Key [_ | Rows] -> (ygc.find Key Rows))

(define ygc.visit
  [] _ _ -> done
  [Key | T] Rows Seen -> (ygc.visit T Rows Seen) where (element? Key Seen)
  [Key | T] Rows Seen ->
    (ygc.expand (ygc.find Key Rows) Key T Rows [Key | Seen]))

(define ygc.expand
  external [F N] T Rows Seen ->
    (do (output "EXTERNAL ~A ~A~%" F N) (ygc.visit T Rows Seen))
  Body [F N] T Rows Seen ->
    (do (output "INTERNAL ~A ~A~%" F N)
        (ygc.visit (ygc.edges Body T) Rows Seen)))

(define ygc.start
  Kernel [Definition Application] ->
    (ygc.visit (ygc.edges Application []) (ygc.index [Definition | Kernel] [] []) [])
  _ _ -> (simple-error "expected one definition and one expression"))

(define ygc.run
  Kernel App ->
    (ygc.start (yb2.parse (read-file-as-bytelist Kernel) [10 10])
               (yb2.parse (read-file-as-bytelist App) [10 10])))
