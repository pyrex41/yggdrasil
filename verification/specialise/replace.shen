\\ Replacing a function by an equivalent one changes no program.
\\ Load ../closed/anvil/model.shen and proof.shen first.

\\ fns and fns2 are the same functions, except that some with one parameter
\\ have another body. Where d answers for the first body, d2 gives the same
\\ answer for the second.
(hol.define replaces
  [[= [replaces d d2 fns fns2]
      [! f [or [= [fns f] [fns2 f]]
               [? p b b2 [and [= [fns f] [some [pair [cons p nil] b]]]
                              [= [fns2 f] [some [pair [cons p nil] b2]]]
                              [! v s [more [d [with p v empty-env] b s]
                                           [d2 [with p v empty-env] b2 s]]]]]]]]])

(hol.theorem more-trans [! a b c [==> [more a b] [more b c] [more a c]]]
  [(hol.simp [more]) (hol.auto [])])

(hol.theorem more-use [! x y [==> [more x y] [~ [= [fst x] timeout]] [= y x]]]
  [(hol.simp [more])])

\\ The case of one function, with its two bodies taken out of the definition.
(hol.theorem replaces-cases
  [! f [==> [replaces d d2 fns fns2]
            [! q [==> [==> [= [fns f] [fns2 f]] q]
                      [! p b b2 [==> [= [fns f] [some [pair [cons p nil] b]]]
                                     [= [fns2 f] [some [pair [cons p nil] b2]]]
                                     [! v s [more [d [with p v empty-env] b s]
                                                  [d2 [with p v empty-env] b2 s]]]
                                     q]]
                      q]]]]
  [(hol.intros [f re q h1 h2]) (hol.simp-at re [replaces]) (hol.use-theorem r re [f])
   (hol.destruct r [same new])
   [cases [(hol.chain [])]
          [(hol.destruct new [p new]) (hol.destruct new [b new]) (hol.destruct new [b2 new])
           (hol.chain [])]]])

(hol.theorem enter-one
  [! vs s [==> [= x [some [pair [cons p nil] b]]] [= y [some [pair [cons p nil] b2]]]
               [! v s [more [d [with p v empty-env] b s] [d2 [with p v empty-env] b2 s]]]
               [more [enter d x vs s] [enter d2 y vs s]]]]
  [(fn hol.induct) (hol.auto []) (hol.cases-on a1) (hol.auto [])])

(hol.theorem enter-replace
  [! f vs s [==> [deepens d d2] [replaces d d2 fns fns2]
                 [more [enter d [fns f] vs s] [enter d2 [fns2 f] vs s]]]]
  [(hol.intros [f vs s de re]) (hol.forward r (hol.thm replaces-cases) [re])
   (hol.use-theorem r r [f]) (hol.apply r)
   [cases [(hol.intros [h]) (hol.simp []) (hol.chain [enter-more])]
          [(hol.intros [p b b2 h1 h2 h3]) (hol.chain [enter-one])]]])

(hol.theorem perform-replace
  [! f v s [==> [deepens d d2] [replaces d d2 fns fns2]
                [more [perform d [act-on fns f v] s] [perform d2 [act-on fns2 f v] s]]]]
  [(hol.intros [f v s de re]) (hol.cases-on f)
   (let Other [(hol.simp []) (hol.chain [deepens-use more-refl])]
     [cases [(hol.cases-on a1) (hol.simp [])
             (hol.forward r (hol.thm replaces-cases) [re])
             (hol.use-theorem r r [a1_p]) (hol.apply r)
             [cases [(hol.intros [h]) (hol.simp []) (hol.chain [perform-more])]
                    [(hol.intros [p b b2 h1 h2 h3]) (hol.simp [])]]]
            Other Other Other Other Other])])

(hol.theorem ev-replace
  [==> [deepens d d2] [replaces d d2 fns fns2]
    [and [! e env s [more [ev port full fns d e env s] [ev port full fns2 d2 e env s]]]
         [! es env s [more [evs port full fns d es env s] [evs port full fns2 d2 es env s]]]]]
  [(hol.intros [de re]) (fn hol.induct) (hol.auto [])
   (hol.chain [then-more catch-more perform-replace open-frozen-more enter-replace branch-more more-refl])])

(hol.define run-at [[= [run-at port full fns k] [lam env e [eval port full fns k e env]]]])

(hol.theorem more-eval
  [! k j e env s [more [eval port full fns k e env s] [eval port full fns [+ k j] e env s]]]
  [(hol.intros [k j e env s]) (hol.simp [more]) (hol.chain [more-calls])])

(hol.theorem replaces-update
  [==> [= [fns f] [some [pair [cons p nil] b]]]
       [! v s [more [d [with p v empty-env] b s] [d2 [with p v empty-env] b2 s]]]
       [replaces d d2 fns [update fns f [pair [cons p nil] b2]]]]
  [(hol.intros [h m]) (hol.simp [replaces update]) (hol.intros [g]) (hol.by-cases c [= g f])
   [cases [(fn hol.right) (hol.exists p) (hol.exists b) (hol.exists b2) (hol.simp [])]
          [(fn hol.left) (hol.simp [])]]])

(hol.theorem replaces-back
  [! fns f p b b2 d2 d
    [==> [= [fns f] [some [pair [cons p nil] b]]]
         [! v s [more [d2 [with p v empty-env] b2 s] [d [with p v empty-env] b s]]]
         [replaces d2 d [update fns f [pair [cons p nil] b2]] fns]]]
  [(hol.intros [fns f p b b2 d2 d h m]) (hol.simp [replaces update]) (hol.intros [g]) (hol.by-cases c [= g f])
   [cases [(fn hol.right) (hol.exists p) (hol.exists b2) (hol.exists b) (hol.simp [])]
          [(fn hol.left) (hol.simp [])]]])

\\ Each call of a replaced function may take n more nested calls.
(hol.define enough.eqs
  [[= [enough n 0] 0]
   [= [enough n [suc k]] [suc [+ [enough n k] n]]]])

(define state-type -> [prod [string -> [opt val]] 'a])
(define run-type -> [env -> exp -> (state-type) -> [prod [res val] (state-type)]])
(define no-calls
  -> [: [lam env e [pair timeout]] (run-type)])

\\ The bodies are compared among the functions fns2, where both are run with
\\ any bound. If they were compared among fns, f could be replaced by a
\\ function that only calls itself.
(hol.theorem one-way
  [! port full fns fns2 p b b2 n
  [==> [! [d (run-type)] [d2 (run-type)] [==> [! v s [more [d [with p v empty-env] b s] [d2 [with p v empty-env] b2 s]]]
                    [replaces d d2 fns fns2]]]
       [! k v s [more [eval port full fns2 k b [with p v empty-env] s]
                      [eval port full fns2 [+ k n] b2 [with p v empty-env] s]]]
       [! k e env [s (state-type)] [more [eval port full fns k e env s] [eval port full fns2 [enough n k] e env s]]]]]
  [(hol.intros [port full fns fns2 p b b2 n re sc]) (fn hol.induct)
   [cases
     [(hol.intros [e env s])
      (hol.have rep [replaces (no-calls) (no-calls) fns fns2]
        [(hol.apply re) (hol.simp [more])])
      (hol.simp []) (hol.chain [ev-replace start-deepens])]
     [(hol.intros [k ih e env s])
      (hol.have up [! e2 env2 s2 [more [eval port full fns k e2 env2 s2]
                                       [eval port full fns2 [+ [enough n k] n] e2 env2 s2]]]
        [(hol.intros [e2 env2 s2])
         (hol.have m [more [eval port full fns2 [enough n k] e2 env2 s2]
                           [eval port full fns2 [+ [enough n k] n] e2 env2 s2]]
           [(hol.chain [more-eval])])
         (hol.use-theorem i ih [e2 env2 s2]) (hol.chain [more-trans])])
      (hol.have d [deepens [run-at port full fns k] [run-at port full fns2 [+ [enough n k] n]]]
        [(hol.simp [deepens run-at])])
      (hol.have rep [replaces [run-at port full fns k] [run-at port full fns2 [+ [enough n k] n]] fns fns2]
        [(hol.apply re) (hol.intros [v s2]) (hol.simp [run-at])
         (hol.use-theorem i ih [b [with p v empty-env] s2])
         (hol.use-theorem j sc [[enough n k] v s2]) (hol.chain [more-trans])])
      (hol.simp-at d [run-at]) (hol.simp-at rep [run-at]) (hol.simp []) (hol.chain [ev-replace])]]])

\\ Equal from some bounds on, so the second answers whenever the first does.
(hol.theorem equal-more
  [! port full g p b b2 n m
    [==> [! k v s [= [eval port full g [+ k n] b [with p v empty-env] s]
                     [eval port full g [+ k m] b2 [with p v empty-env] s]]]
         [! k v s [more [eval port full g k b [with p v empty-env] s]
                        [eval port full g [+ k m] b2 [with p v empty-env] s]]]]]
  [(hol.intros [port full g p b b2 n m h k v s])
   (hol.have a [more [eval port full g k b [with p v empty-env] s]
                     [eval port full g [+ k n] b [with p v empty-env] s]] [(hol.chain [more-eval])])
   (hol.simp-at a []) (hol.chain [])])

(hol.theorem equal-back
  [! port full g p b b2 n m
    [==> [! k v s [= [eval port full g [+ k n] b [with p v empty-env] s]
                     [eval port full g [+ k m] b2 [with p v empty-env] s]]]
         [! k v s [more [eval port full g k b2 [with p v empty-env] s]
                        [eval port full g [+ k n] b [with p v empty-env] s]]]]]
  [(hol.intros [port full g p b b2 n m h k v s])
   (hol.have a [more [eval port full g k b2 [with p v empty-env] s]
                     [eval port full g [+ k m] b2 [with p v empty-env] s]] [(hol.chain [more-eval])])
   (hol.simp []) (hol.chain [])])

\\ The bodies b and b2 are equal, with n and m nested calls to spare, both
\\ before and after f is replaced. Then any expression, in any state, ends with
\\ the same result and state for both systems, or for neither.
(hol.theorem replace
  [! port full fns f p b b2 n m
    [==> [= [fns f] [some [pair [cons p nil] b]]]
         [! k v s [= [eval port full fns [+ k n] b [with p v empty-env] s]
                     [eval port full fns [+ k m] b2 [with p v empty-env] s]]]
         [! k v s [= [eval port full [update fns f [pair [cons p nil] b2]] [+ k n] b [with p v empty-env] s]
                     [eval port full [update fns f [pair [cons p nil] b2]] [+ k m] b2 [with p v empty-env] s]]]
         [! k e env s
           [and [==> [~ [= [fst [eval port full fns k e env s]] timeout]]
                     [= [eval port full [update fns f [pair [cons p nil] b2]] [enough m k] e env s]
                        [eval port full fns k e env s]]]
                [==> [~ [= [fst [eval port full [update fns f [pair [cons p nil] b2]] k e env s]] timeout]]
                     [= [eval port full fns [enough n k] e env s]
                        [eval port full [update fns f [pair [cons p nil] b2]] k e env s]]]]]]]
  [(hol.intros [port full fns f p b b2 n m h old new k e env s])
   (hol.use-theorem there equal-more [port full [update fns f [pair [cons p nil] b2]] p b b2 n m])
   (hol.use-theorem back equal-back [port full fns p b b2 n m])
   (hol.have a [more [eval port full fns k e env s]
                     [eval port full [update fns f [pair [cons p nil] b2]] [enough m k] e env s]]
     [(hol.use-theorem w one-way [port full fns [update fns f [pair [cons p nil] b2]] p b b2 m]) (hol.apply w)
      [cases [(hol.chain [replaces-update])] [(hol.chain [])]]])
   (hol.have z [more [eval port full [update fns f [pair [cons p nil] b2]] k e env s]
                     [eval port full fns [enough n k] e env s]]
     [(hol.use-theorem w one-way [port full [update fns f [pair [cons p nil] b2]] fns p b2 b n]) (hol.apply w)
      [cases [(hol.intros [d d2 c]) (hol.use-theorem r replaces-back [fns f p b b2 d d2]) (hol.chain [])] [(hol.chain [])]]])
   (fn hol.split) (hol.chain [more-use])])

\\ Look a function up after f is replaced.
(hol.theorem update-same [! fns f v [= [[update fns f v] f] [some v]]]
  [(hol.simp [update])])
(hol.theorem update-other
  [! fns f v g w [==> [= [= g f] false] [= [fns g] [some w]] [= [[update fns f v] g] [some w]]]]
  [(hol.simp [update])])
