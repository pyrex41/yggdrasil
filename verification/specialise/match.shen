\\ Show that one run gives every answer that another gives, by taking both step
\\ by step. Nothing here need be trusted: the kernel checks each step.

\\ -------------------- rules --------------------
(hol.theorem more-go
  [! r s f g [==> [! v s1 [more [f v s1] [g v s1]]] [more [go r s f] [go r s g]]]]
  [(hol.intros [r s f g h]) (hol.chain [go-more more-refl])])
(hol.theorem more-choose
  [! v s x y x2 y2 [==> [more x x2] [more y y2] [more [choose v x y s] [choose v x2 y2 s]]]]
  [(hol.simp [choose]) (hol.chain [branch-more])])
(hol.theorem then-ret [! m [= m [then m [lam v s1 [pair [ok v] s1]]]]]
  [(hol.intros [m]) (hol.cases-on m) (hol.simp []) (hol.cases-on x) (hol.simp [])])
(hol.theorem ret-go [! r s [= [pair r s] [go r s [lam v s1 [pair [ok v] s1]]]]]
  [(hol.intros [r s]) (hol.cases-on r) (hol.simp [])])

(hol.theorem below-step
  [! port full fns k env b s [more [below port full fns k env b s]
                                   [ev port full fns [below port full fns k] b env s]]]
  [(hol.intros [port full fns]) (fn hol.induct)
   [cases
     [(hol.simp []) (hol.chain [more-timeout])]
     [(hol.intros [k ih env b s]) (hol.drop ih)
      (hol.use-theorem d below-deepens [k [suc 0]]) (hol.simp-at d [add-suc add-0])
      (hol.simp [eval-ev]) (hol.chain [ev-more])]]])
(hol.theorem unfold-first
  [! port full fns k env b s f y
    [==> [more [then [ev port full fns [below port full fns k] b env s] f] y]
         [more [then [below port full fns k env b s] f] y]]]
  [(hol.intros [port full fns k env b s f y h])
   (hol.have a [more [then [below port full fns k env b s] f]
                     [then [ev port full fns [below port full fns k] b env s] f]]
     [(hol.chain [then-more below-step more-refl])])
   (hol.chain [more-trans])])
(hol.theorem unfold-second
  [! port full fns env b s f y
    [==> [more y [then [ev port full fns [answer port full fns] b env s] f]]
         [more y [then [answer port full fns env b s] f]]]]
  [(hol.intros [port full fns env b s f y h])
   (hol.have a [more [then [ev port full fns [answer port full fns] b env s] f]
                     [then [answer port full fns env b s] f]]
     [(hol.chain [then-more answer-step more-refl])])
   (hol.chain [more-trans])])
(hol.theorem same-call
  [! port full fns k env b s [more [below port full fns k env b s] [answer port full fns env b s]]]
  [(hol.chain [answer-below])])

(hol.theorem first-call
  [! port full fns env b s y [more [below port full fns 0 env b s] y]]
  [(hol.simp []) (hol.chain [more-timeout])])
(hol.theorem next-call
  [! port full fns k env b s env2 b2
    [==> [more [ev port full fns [below port full fns k] b env s]
               [ev port full fns [answer port full fns] b2 env2 s]]
         [more [below port full fns [suc k] env b s] [answer port full fns env2 b2 s]]]]
  [(hol.intros [port full fns k env b s env2 b2 h]) (hol.simp [eval-ev])
   (hol.chain [more-trans answer-step])])
(hol.theorem by-calls
  [! p [==> [p 0] [! k [==> [p k] [p [suc k]]]] [! k [p k]]]]
  [(hol.intros [p z st]) (fn hol.induct) (hol.chain [])])

\\ -------------------- using them --------------------
\\ A rule's conclusion, with its premises proved in turn by the functions given.
(define match.rule
  Name Args Solvers ->
    (hol.foldl (/. Th Solve (hol.r-mp Th (Solve (hd (hol.dest-imp (hol.thm-concl Th))))))
               (hol.beta-thm (hol.specialise Args (hol.thm Name))) Solvers))

\\ From |- X = X2, |- Y = Y2 and |- more X2 Y2 to |- more X Y.
(define match.from
  ThX ThY Th [app [app More X] Y] ->
    (let Eq (hol.comb (hol.comb same ThX More X) ThY [app More X] Y)
      (if (= Eq same) Th (hol.r-eq-mp (hol.hol-sym Eq) Th))))

\\ Take a run to its first primitive, test or call, or to its end.
(define match.head
  SS Tm -> (let Th1 (run.steps SS Tm)
                Th (hol.then-conv Th1 (hol.simp-conv [[] [] -1] (hol.after Th1 Tm)))
                Tm1 (hol.after Th Tm)
                C (hol.head-name Tm1)
             (cases (match.call? C) (hol.then-conv Th (match.ret then-ret [Tm1]))
                    (= C pair) (hol.then-conv Th (run.full SS Tm1))
                    (element? C [go choose then]) Th
                    true (error "cannot follow ~A" (hol.show Tm1)))))

(define match.call?
  C -> (element? C [below answer]))

(define match.ret
  Name Args -> (hol.beta-thm (hol.specialise Args (hol.thm Name))))

(define match.fail
  X Y -> (error "not shown to be the same.~%First: ~A~%Second: ~A" (hol.show X) (hol.show Y)))

\\ Env is [Rules Known Side]. Known holds what is known of the loops: theorems
\\ |- more (below ...) (answer ...), each with the variables that may be
\\ anything. Side says which run is the original, first or second.
\\ |- more X Y, where at most Fuel more calls are followed on each path.
(define match.more
  Env Fuel [app [app More X] Y] ->
    (let SS (hd Env)
         ThX (match.head SS X)
         ThY (match.head SS Y)
         X1 (hol.after ThX X)
         Y1 (hol.after ThY Y)
         GoX (match.as-go X1 (hol.head-name Y1))
         GoY (match.as-go Y1 (hol.head-name X1))
         X2 (hol.after GoX X1)
         Y2 (hol.after GoY Y1)
      (match.from (hol.then-conv ThX GoX) (hol.then-conv ThY GoY)
                  (match.heads Env Fuel [(hol.head-name X2) | (hol.args X2)] [(hol.head-name Y2) | (hol.args Y2)] X2 Y2)
                  [app [app More X] Y])))

(define match.as-go
  X go -> (match.ret ret-go (hol.args X))  where (= (hol.head-name X) pair)
  _ _ -> same)

(define match.heads
  _ _ [pair | _] [pair | _] X Y -> (match.rule more-refl [X] [])  where (hol.alpha-eq? X Y)
  Env Fuel [go R S F] [go R2 S2 G] X Y ->
    (match.rule more-go [R S F G] [(match.all Env Fuel)])
    where (and (hol.alpha-eq? R R2) (hol.alpha-eq? S S2))
  Env Fuel [choose V A B S] [choose V2 A2 B2 S2] X Y ->
    (match.rule more-choose [V S A B A2 B2] [(match.more Env Fuel) (match.more Env Fuel)])
    where (and (hol.alpha-eq? V V2) (hol.alpha-eq? S S2))
  Env Fuel [then M F] [then M2 G] X Y ->
    (let Th (match.calls Env M M2)
      (if (= Th none)
          (match.unfold Env Fuel X Y)
          (match.rule then-more [M M2 F G] [(/. P Th) (match.all Env Fuel)])))
  Env Fuel _ _ X Y -> (match.unfold Env Fuel X Y)
    where (or (= (hol.head-name X) then) (= (hol.head-name Y) then))
  _ _ _ _ X Y -> (match.fail X Y))

\\ For all v and s.
(define match.all
  Env Fuel [app [const ! T] [abs N Ty B]] ->
    (let V [var (gensym v) Ty]
         Body (hol.subst-term [[[var N Ty] V]] B)
      (match.generalise V (match.all Env Fuel Body) [app [const ! T] [abs N Ty B]]))
  Env Fuel Tm -> (match.more Env Fuel Tm))

(define match.generalise
  V Th Goal -> (hol.r-eq-mp (hol.r-refl Goal) (hol.forall-intro V Th)))

\\ |- more M M2 for two calls, from what is known of the loops, or none.
(define match.calls
  [_ Ih _] M M2 -> (match.same M M2 (match.known Ih M M2)))

(define match.same
  M M2 none -> (let Th (trap-error (match.rule same-call (hol.args M) []) (/. E none))
                 (if (or (= Th none) (not (hol.alpha-eq? (match.right Th) M2))) none Th))
  _ _ Th -> Th)

(define match.known
  [] _ _ -> none
  [[Vs Th] | Ih] M M2 ->
    (let C (hol.thm-concl Th)
         Fixed (hol.without-all Vs (hol.fvars C))
         R (hol.match Fixed (match.left Th) M)
         Found (if (= R fail) none (hol.inst-sub R Th))
      (if (or (= Found none) (not (hol.alpha-eq? (match.right Found) M2))) (match.known Ih M M2) Found)))

\\ Go into a call: the original's, unless it is waiting at something else or the
\\ other run has not reached its loop.
(define match.unfold
  _ 0 _ _ -> (error "this may not end: more than 64 nested calls")
  Env Fuel X Y ->
    (let Side (hd (tl (tl Env)))
         CallX (= (hol.head-name X) then)
         CallY (= (hol.head-name Y) then)
         First (if (= Side first) CallX (not CallY))
      (if First
          (let A (hol.args X)
            (match.rule unfold-first (append (hol.args (hd A)) [(hd (tl A)) Y])
                        [(match.more Env (- Fuel 1))]))
          (let A (hol.args Y)
            (match.rule unfold-second (append (hol.args (hd A)) [(hd (tl A)) X])
                        [(match.more Env (- Fuel 1))])))))

(define match.for-all
  Vs Th -> (hol.foldl (/. T V (hol.forall-intro V T)) Th Vs))

\\ The sides of |- more M M2.
(define match.left
  Th -> (hd (hol.args (hol.thm-concl Th))))
(define match.right
  Th -> (hd (tl (hol.args (hol.thm-concl Th)))))
