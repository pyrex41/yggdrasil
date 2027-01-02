\\ Replacing a function by an equivalent one changes no program.
\\ Load answer.shen first.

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

(define state-type -> [prod [string -> [opt val]] 'a])
(define run-type -> [env -> exp -> (state-type) -> [prod [res val] (state-type)]])

\\ The bodies are compared among the functions fns2, where both are run. If
\\ they were compared among fns, f could be replaced by a function that only
\\ calls itself.
(hol.theorem one-way
  [! port full fns fns2 p b b2
    [==> [! [d (run-type)] [d2 (run-type)]
           [==> [! v s [more [d [with p v empty-env] b s] [d2 [with p v empty-env] b2 s]]]
                [replaces d d2 fns fns2]]]
         [! k v s [more [below port full fns2 k [with p v empty-env] b s]
                        [answer port full fns2 [with p v empty-env] b2 s]]]
         [! k env e [s (state-type)] [more [below port full fns k env e s] [answer port full fns2 env e s]]]]]
  [(hol.intros [port full fns fns2 p b b2 re sc]) (fn hol.induct)
   [cases
     [(hol.simp []) (hol.chain [more-timeout])]
     [(hol.intros [k ih env e s])
      (hol.have d [deepens [below port full fns k] [answer port full fns2]] [(hol.simp [deepens])])
      (hol.have rep [replaces [below port full fns k] [answer port full fns2] fns fns2]
        [(hol.apply re) (hol.intros [v s2])
         (hol.use-theorem i ih [[with p v empty-env] b s2])
         (hol.have j [more [answer port full fns2 [with p v empty-env] b s2]
                           [answer port full fns2 [with p v empty-env] b2 s2]]
           [(hol.chain [answer-least])])
         (hol.drop ih) (hol.chain [more-trans])])
      (hol.have w [more [ev port full fns [below port full fns k] e env s]
                        [ev port full fns2 [answer port full fns2] e env s]] [(hol.chain [ev-replace])])
      (hol.use-theorem st answer-step [e env s])
      (hol.simp [eval-ev]) (hol.drop ih) (hol.chain [more-trans answer-step])]]])

\\ Each of the bodies b and b2 gives the answer of the other, b2 after f is
\\ replaced and b before. Then any expression, in any state, has the
\\ same answer in both systems: the same result and state, or no end.
(hol.theorem replace
  [! port full fns f p b b2
    [==> [= [fns f] [some [pair [cons p nil] b]]]
         [! k v s [more [below port full [update fns f [pair [cons p nil] b2]] k [with p v empty-env] b s]
                        [answer port full [update fns f [pair [cons p nil] b2]] [with p v empty-env] b2 s]]]
         [! k v s [more [below port full fns k [with p v empty-env] b2 s]
                        [answer port full fns [with p v empty-env] b s]]]
         [! env e s [= [answer port full [update fns f [pair [cons p nil] b2]] env e s]
                       [answer port full fns env e s]]]]]
  [(hol.intros [port full fns f p b b2 h new old env e s])
   (hol.have a [! k env e s [more [below port full fns k env e s]
                                  [answer port full [update fns f [pair [cons p nil] b2]] env e s]]]
     [(hol.use-theorem w one-way [port full fns [update fns f [pair [cons p nil] b2]] p b b2]) (hol.apply w)
      [cases [(hol.chain [replaces-update])] [(hol.chain [])]]])
   (hol.have z [! k env e s [more [below port full [update fns f [pair [cons p nil] b2]] k env e s]
                                  [answer port full fns env e s]]]
     [(hol.use-theorem w one-way [port full [update fns f [pair [cons p nil] b2]] fns p b2 b]) (hol.apply w)
      [cases [(hol.intros [d d2 c]) (hol.use-theorem r replaces-back [fns f p b b2 d d2]) (hol.chain [])] [(hol.chain [])]]])
   (hol.drop new) (hol.drop old) (hol.apply same-answer) (hol.chain [])])

\\ Look a function up after f is replaced.
(hol.theorem update-same [! fns f v [= [[update fns f v] f] [some v]]]
  [(hol.simp [update])])
(hol.theorem update-other
  [! fns f v g w [==> [= [= g f] false] [= [fns g] [some w]] [= [[update fns f v] g] [some w]]]]
  [(hol.simp [update])])
