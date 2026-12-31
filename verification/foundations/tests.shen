(define yr.proof
  -> [induct [[right] [fold 0]] [[head-ok] [ih] [introduce 1 0] [fold 0]]])

(define yr.require
  true -> true
  _ -> (simple-error "unexpected replay verdict"))

(define yr.reject
  Proof Goal -> (yr.require (trap-error (do (yr.replay Proof Goal) false) (/. E true))))

(define yr.prefix
  0 Rest -> Rest
  N Rest -> [[right] | (yr.prefix (- N 1) Rest)])

(define yr.test
  [induct B S] -> (let G [forall [p xs ys] [implies [and [closed xs] [closed ys]]
                                    [closed [append xs ys]]]]
                       P (yr.proof)
                       Report (yr.replay P G)
    (do (yr.require (= Report [[conclusion G] [hypotheses []] [axioms []]
          [definitions [append closed]] [rules [list-induction]] [dependencies []]]))
        (yr.require (trap-error (do (yr.reject P G) false) (/. E true)))
        (yr.reject P [closed xs])
        (yr.reject [induct [[ih]] S] G)
        (yr.reject [induct B [[fold 0]]] G)
        (yr.reject [induct B [[assume h]]] G)
        (yr.reject [induct B [[head-ok] [tail-ok] [introduce 1 0] [fold 0]]] G)
        (yr.reject [induct B [[head-ok] [ih] [introduce 0 1] [fold 0]]] G)
        (yr.reject [induct B (yr.prefix 240 [[right]])] G)
        (yr.reject [induct B (yr.prefix 253 S)] G)
        (yr.require (= Report (yr.replay [induct B (yr.prefix 252 S)] G)))
        (output "~S~%" Report))))

(yr.test (yr.proof))
