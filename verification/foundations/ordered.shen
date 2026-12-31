\\ A witness has one byte per definition, K (75) or D (68).
\\ Parse each inventory independently. Compare original bytes including
\\ arguments, quoted payloads and the two file delimiters.
(define yo.rows
  [] _ -> []
  [[s A B [[a _ _ "defun"] [a _ _ F] [s _ _ _] _]] | T] Seen ->
    [[F (+ 2 (- B A))] | (yo.rows T [F | Seen])]
      where (not (element? F Seen))
  _ _ -> (simple-error "invalid ordered definitions"))

(define yo.skip
  0 B -> B
  N [_ | T] -> (yo.skip (- N 1) T))

(define yo.equal
  0 B R -> [B R]
  N [C | Bs] [C | Rs] -> (yo.equal (- N 1) Bs Rs)
  _ _ _ -> (simple-error "changed bytes"))

(define yo.walk
  [] [] [] [[] []] -> ordered-deletion
  [75 | W] [[F N] | Bs] [[F N] | Rs] [B R] ->
    (yo.walk W Bs Rs (yo.equal N B R))
  [68 | W] [[_ N] | Bs] Rs [B R] ->
    (yo.walk W Bs Rs [(yo.skip N B) R])
  _ _ _ _ -> (simple-error "wrong ordered witness"))

(define yo.replay
  B R W -> (yo.walk W (yo.rows (yb2.parse B [10 10]) [])
                       (yo.rows (yb2.parse R [10 10]) []) [B R]))

(define yo.files
  -> (yo.replay (read-file-as-bytelist "before") (read-file-as-bytelist "after")
                (read-file-as-bytelist "witness")))
