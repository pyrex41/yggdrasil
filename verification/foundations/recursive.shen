\\ Closed first-order fragment. Only the checker constructs formulas.
(define yr.goal
  -> [forall [p xs ys] [implies [and [closed xs] [closed ys]]
                                  [closed [append xs ys]]]])

(define yr.ref
  0 [H | _] -> H
  I [_ | T] -> (yr.ref (- I 1) T) where (and (integer? I) (> I 0))
  _ _ -> (simple-error "invalid local reference"))

(define yr.cons
  [holds h] [closed L] -> [closed [cons h L]]
  _ _ -> (simple-error "cons requires head and closed tail"))

(define yr.fold
  [closed ys] -> [closed [append nil-list ys]]
  [closed [cons h [append t ys]]] -> [closed [append [cons h t] ys]]
  _ -> (simple-error "append equation does not match"))

(define yr.step
  _ [right] _ -> [closed ys]
  successor [head-ok] _ -> [holds h]
  successor [tail-ok] _ -> [closed t]
  successor [ih] _ -> [closed [append t ys]]
  _ [introduce I J] Tab -> (yr.cons (yr.ref I Tab) (yr.ref J Tab))
  _ [fold I] Tab -> (yr.fold (yr.ref I Tab))
  _ _ _ -> (simple-error "unsupported rule or context"))

(define yr.walk
  _ [] [H | _] _ -> H
  C [S | Ss] Tab N -> (yr.walk C Ss [(yr.step C S Tab) | Tab] (- N 1))
                      where (> N 0)
  _ _ _ _ -> (simple-error "empty, malformed or oversized proof"))

(define yr.induct
  [closed [append nil-list ys]] [closed [append [cons h t] ys]] ->
    [[conclusion (yr.goal)] [hypotheses []] [axioms []]
     [definitions [append closed]] [rules [list-induction]]
     [dependencies []]]
  _ _ -> (simple-error "wrong induction cases"))

(define yr.replay
  [induct Base Step] Goal ->
    (yr.induct (yr.walk empty Base [] 256) (yr.walk successor Step [] 256))
      where (= Goal (yr.goal))
  _ _ -> (simple-error "wrong theorem or proof shape"))
