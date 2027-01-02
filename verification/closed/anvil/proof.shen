\\ The closed profile: an accepted program runs the same without the kernel.
\\ Assumptions and scope are in ../README.md.

\\ -------------------- values stay clean, calls stay inside --------------------

(hol.define extends
  [[= [extends c d]
      [and [= [names d] [names c]] [= [prims d] [prims c]] [= [writes d] [writes c]]
           [= [shared d] [shared c]]
           [! g [==> [assigned c g] [assigned d g]]]
           [! f n [==> [= [ready c f] [some n]] [= [ready d f] [some n]]]]]]])

(hol.theorem extends-facts
  [! c d [==> [extends c d]
    [and [= [names d] [names c]] [= [prims d] [prims c]] [= [writes d] [writes c]]
         [= [shared d] [shared c]]
         [! g [==> [assigned c g] [assigned d g]]]
         [! f n [==> [= [prims c f] [some n]] [= [prims d f] [some n]]]]
         [! g [==> [writes c g] [writes d g]]]
         [! f n [==> [= [ready c f] [some n]] [= [ready d f] [some n]]]]]]]
  [(hol.intros [c d h]) (hol.simp-at h [extends]) (hol.auto []) (hol.chain [])])

(hol.theorem lit-ok-mono
  [! l c d [==> [extends c d] [lit-ok c l] [lit-ok d l]]]
  [(fn hol.induct) (hol.auto []) (hol.forward g extends-facts [h1]) (hol.auto [])])

(hol.theorem fine-mono
  [and [! e c d scope [==> [extends c d] [fine c e scope] [fine d e scope]]]
       [! es c d scope [==> [extends c d] [fines c es scope] [fines d es scope]]]]
  [(fn hol.induct) (hol.auto [])
   (hol.chain [lit-ok-mono extends-facts])])

(hol.theorem clean-mono
  [and [! v c d [==> [extends c d] [clean c v] [clean d v]]]
       [! env c d [==> [extends c d] [cleans c env] [cleans d env]]]]
  [(fn hol.induct) (hol.auto []) (hol.chain [lit-ok-mono fine-mono])])

(hol.theorem cleans-lookup
  [! env x v [==> [cleans c env] [= [lookup x env] [some v]] [clean c v]]]
  [(fn hol.induct) (hol.auto []) (hol.chain [])])

(hol.theorem cleans-zip
  [! ps vs [==> [= [len ps] [len vs]] [all [clean c] vs] [cleans c [zip ps vs]]]]
  [(fn hol.induct) (hol.auto []) (hol.cases-on vs) (hol.auto [])])

(hol.theorem dom-zip
  [! ps vs [==> [= [len ps] [len vs]] [= [dom [zip ps vs]] ps]]]
  [(fn hol.induct) (hol.auto []) (hol.cases-on vs) (hol.auto [])])

(hol.simp-always [(hol.thm dom-zip)])

(hol.theorem scope-lookup
  [! env x [==> [mem x [dom env]] [? v [= [lookup x env] [some v]]]]]
  [(fn hol.induct) (hol.auto []) (hol.chain [])])

\\ -------------------- two runs side by side --------------------

\\ near: the same world, and globals that agree.
(hol.define near
  [[= [near c s s2] [and [agree c [fst s] [fst s2]] [= [snd s] [snd s2]]]]])

\\ same: the full run went out, or both runs did the same.
(hol.define same
  [[= [same c q m m2]
      [or [= [fst m] out]
          [and [= [fst m] [fst m2]] [near c [snd m] [snd m2]] [good c q [fst m]]]]]])

(hol.theorem go-same
  [! r s r2 s2 f f2
    [==> [same c q [pair r s] [pair r2 s2]]
         [! v s s2 [==> [q v] [near c s s2] [same c q2 [f v s] [f2 v s2]]]]
         [same c q2 [go r s f] [go r2 s2 f2]]]]
  [(fn hol.induct) (hol.auto [same]) (hol.chain [])])
(hol.theorem then-same
  [! q2 m m2 f f2
    [==> [same c q m m2]
         [! v s s2 [==> [q v] [near c s s2] [same c q2 [f v s] [f2 v s2]]]]
         [same c q2 [then m f] [then m2 f2]]]]
  [(hol.intros [q2 m m2 f f2]) (hol.cases-on m) (hol.cases-on m2) (hol.auto []) (hol.chain [go-same])])

(hol.theorem rescue-same
  [! r s r2 s2 f f2
    [==> [same c q [pair r s] [pair r2 s2]]
         [! e s s2 [==> [clean c e] [near c s s2] [same c q [f e s] [f2 e s2]]]]
         [same c q [rescue r s f] [rescue r2 s2 f2]]]]
  [(fn hol.induct) (hol.auto [same]) (hol.chain [])])
(hol.theorem catch-same
  [! m m2 f f2
    [==> [same c q m m2]
         [! e s s2 [==> [clean c e] [near c s s2] [same c q [f e s] [f2 e s2]]]]
         [same c q [catch m f] [catch m2 f2]]]]
  [(hol.intros [m m2 f f2]) (hol.cases-on m) (hol.cases-on m2) (hol.auto []) (hol.chain [rescue-same])])

(hol.theorem agree-update
  [! t t2 g v [==> [agree c t t2] [clean c v] [agree c [update t g v] [update t2 g v]]]]
  [(hol.auto [agree update]) (hol.chain [])])

\\ -------------------- what swap can do --------------------

(hol.theorem swap-refl [! e [swap scope e e]] [(hol.chain [swap.rules])])

(define only-itself
  E -> (hol.prove [= [swap scope E e2] [= e2 E]]
         [(hol.by-cases h [= e2 E]) (hol.simp [swap-refl])
          (hol.simp []) (hol.intros [k]) (hol.forward j swap.cases [k]) (hol.auto [])]))
(hol.save swap-simple
  (hol.conj-thms (map (fn only-itself)
    [[quote l] [local x] [prim p es] [call f es] [appl a b] [thaw a] [bind x a b]
     [lambda x b] [freeze b] [set g a] [global g] [match-fail f]])))

\\ -------------------- applying a clean value --------------------

\\ alike: what the two systems do one call further down.
(hol.define alike
  [[= [alike c deeper deeper2]
      [! e env e2 s s2
        [==> [swap [dom env] e e2] [fine c e2 [dom env]] [cleans c env] [near c s s2]
             [same c [clean c] [deeper env e s] [deeper2 env e2 s2]]]]]])

(hol.theorem alike-use
  [! env e e2 s s2
    [==> [alike c deeper deeper2] [swap [dom env] e e2] [fine c e2 [dom env]] [cleans c env]
         [near c s s2] [same c [clean c] [deeper env e s] [deeper2 env e2 s2]]]]
  [(hol.intros [env e e2 s s2 h]) (hol.simp-at h [alike]) (hol.chain [])])

(hol.theorem sealed-names
  [! f [==> [sealed c full slice] [~ [names c f]] [and [= [full f] none] [= [slice f] none]]]]
  [(hol.intros [f h k]) (hol.simp-at h [sealed]) (hol.destruct h [a b]) (hol.destruct b [b d])
   (hol.by-cases u [= [full f] none]) (hol.by-cases w [= [slice f] none])
   (hol.simp []) (hol.chain [])])

(hol.simp-always [(hol.prove [= [same c q [pair r s] [pair r s2]] [or [= r out] [and [near c s s2] [good c q r]]]]
                    [(hol.simp [same])])])

\\ Applying a clean value reaches checked code or fails, alike in both.
(hol.theorem perform-lit-same
  [! l v s s2
    [==> [alike c deeper deeper2] [sealed c full slice] [lit-ok c l] [clean c v] [near c s s2]
         [same c [clean c] [perform deeper [act-lit l full v] s] [perform deeper2 [act-lit l slice v] s2]]]]
  [(fn hol.induct)
   (hol.auto []) (hol.forward k sealed-names [h2 h3]) (hol.auto [])])
(hol.theorem perform-same
  [! f v s s2
    [==> [alike c deeper deeper2] [sealed c full slice] [clean c f] [clean c v] [near c s s2]
         [same c [clean c] [perform deeper [act-on full f v] s] [perform deeper2 [act-on slice f v] s2]]]]
  [(fn hol.induct) (hol.auto []) (hol.chain [perform-lit-same alike-use swap-refl])])

\\ -------------------- one level of calls --------------------

(hol.theorem branch-same
  [! v s s2
    [==> [near c s s2]
         [same c [clean c] [f s] [f2 s2]] [same c [clean c] [g s] [g2 s2]]
         [same c [clean c] [branch v f g s] [branch v f2 g2 s2]]]]
  [(fn hol.induct) (hol.auto []) (hol.cases-on a1) (hol.auto [])])

(hol.theorem open-frozen-same
  [! f s s2
    [==> [alike c deeper deeper2] [clean c f] [near c s s2]
         [same c [clean c] [open-frozen deeper f s] [open-frozen deeper2 f s2]]]]
  [(fn hol.induct) (hol.auto []) (hol.chain [alike-use swap-refl])])

(hol.theorem enter-same
  [! f n vs s s2
    [==> [alike c deeper deeper2] [sealed c full slice] [= [ready c f] [some n]]
         [all [clean c] vs] [= [len vs] n] [near c s s2]
         [same c [clean c] [enter deeper [full f] vs s] [enter deeper2 [slice f] vs s2]]]]
  [(hol.intros [f n vs s s2 al se rd cl le ne]) (hol.simp-at se [sealed])
   (hol.destruct se [a b]) (hol.destruct b [b d]) (hol.forward u d [rd]) (hol.auto [])
   (hol.chain [alike-use dom-zip cleans-zip])])

\\ The state stays the same except for the globals, which both runs set alike.
(hol.theorem near-set
  [! s s2 g v [==> [near c s s2] [clean c v]
    [near c [pair [update [fst s] g v] [snd s]] [pair [update [fst s2] g v] [snd s2]]]]]
  [(hol.auto [near]) (hol.chain [agree-update])])

(hol.theorem near-agree
  [! c s s2 [==> [near c s s2] [agree c [fst s] [fst s2]]]] [(hol.auto [near])])

(hol.theorem near-get
  [! s s2 g [==> [near c s s2] [assigned c g]
    [same c [clean c] [pair [found [fst s g]] s] [pair [found [fst s2 g]] s2]]]]
  [(hol.intros [s s2 g h k]) (hol.forward ag near-agree [h])
   (hol.simp-at ag [agree]) (hol.destruct ag [a b]) (hol.destruct b [b d])
   (hol.have sh [shared c g] [(hol.chain [])])
   (hol.have nn [~ [= [fst s g] none]] [(hol.chain [])])
   (hol.have e [= [fst s g] [fst s2 g]] [(hol.chain [])])
   (hol.have q [! v [==> [= [fst s g] [some v]] [clean c v]]] [(hol.chain [])])
   (hol.drop a) (hol.drop b) (hol.drop d)
   (hol.cases-on [fst s2 g]) (hol.auto []) (hol.chain [])])

(hol.theorem port-ok-here
  [! c port [==> [port-ok c port] [port-ok-at c port]]]
  [(hol.intros [c port h]) (hol.simp-at h [port-ok])
   (hol.use-theorem k h [[ready c] [assigned c]])
   (hol.have e [= [with-assigned [with-ready c [ready c]] [assigned c]] c]
     [(hol.drop h) (hol.drop k) (hol.cases-on c) (hol.simp [])])
   (hol.drop h) (hol.simp-at k []) (hol.simp [])])
(hol.theorem port-good
  [! c port p vs w [==> [port-ok c port] [= [prims c p] [some [len vs]]] [all [clean c] vs]
    [good c [clean c] [fst [port p vs w]]]]]
  [(hol.intros [c port p vs w h]) (hol.forward k port-ok-here [h]) (hol.simp-at k [port-ok-at])
   (hol.auto [])])
(hol.theorem port-absvector?
  [! c port v w [==> [port-ok c port] [clean c v]
    [= [port "absvector?" [cons v nil] w] [pair [ok [atom [lbool false]]] w]]]]
  [(hol.intros [c port v w h]) (hol.forward k port-ok-here [h]) (hol.simp-at k [port-ok-at])
   (hol.auto [])])
(hol.theorem port-str
  [! c port v w e [==> [port-ok c port] [clean c v]
    [~ [= [fst [port "str" [cons v nil] w]] [err e]]]]]
  [(hol.intros [c port v w e h]) (hol.forward k port-ok-here [h]) (hol.simp-at k [port-ok-at])
   (hol.auto [])])

(hol.theorem prim-same
  [! p vs s s2
    [==> [port-ok c port] [= [prims c p] [some [len vs]]] [all [clean c] vs] [near c s s2]
      [same c [clean c]
        [pair [fst [port p vs [snd s]]] [pair [fst s] [snd [port p vs [snd s]]]]]
        [pair [fst [port p vs [snd s2]]] [pair [fst s2] [snd [port p vs [snd s2]]]]]]]]
  [(hol.auto [near]) (fn hol.right) (hol.chain [port-good])])

(hol.theorem local-good
  [! x env [==> [mem x [dom env]] [cleans c env] [good c [clean c] [found [lookup x env]]]]]
  [(hol.intros [x env m k]) (hol.forward f scope-lookup [m]) (hol.destruct f [v f])
   (hol.simp []) (hol.chain [cleans-lookup])])

\\ -------------------- the two runs of one expression --------------------

\\ The values of a list of arguments: clean, and as many as there are arguments.
(hol.define full-row
  [[= [full-row c n vs] [and [all [clean c] vs] [= [len vs] n]]]])

(define run-a
  E Env S -> [ev port true full deeper E Env S])
(define run-b
  E Env S -> [ev port false slice deeper2 E Env S])

\\ The goal is about then M F and then M2 F2. By Same, M and M2 end alike. Go on
\\ with F and F2, from a value V and states S and S2. Facts has names for the
\\ facts about these.
(define after-same
  Rule Same By V S S2 Facts ->
    [(hol.have both Same By) (hol.apply-to Rule [both]) (hol.drop both)
     (hol.intros (append [V S S2] Facts)) (hol.rewrite [])])

\\ The same for two runs of an expression that the induction covers.
(define after-exp
  Rule Ih E E2 Env [S S2] V [T T2] Facts ->
    (after-same Rule [same c [clean c] (run-a E Env S) (run-b E2 Env S2)]
                [(hol.apply Ih) (hol.simp [swap-refl])] V T T2 Facts))

(define after-exps
  Ih Es V Facts ->
    (after-same then-same [same c [full-row c [lens Es]] [evs port true full deeper Es env s]
                                                         [evs port false slice deeper2 Es env s2]]
                [(hol.apply Ih) (hol.simp [])] V t t2 Facts))

(set *swapped* [e2 s s2 sw fi cl ne])
(define start
  Names -> [(hol.intros (append Names (value *swapped*))) (hol.simp-at sw [swap-simple])
            (hol.simp-at fi []) (hol.rewrite [])])

(define finish
  -> (hol.chain [perform-same open-frozen-same alike-use swap-refl]))

(hol.theorem rescue-nothing
  [! r s f [==> [! e [~ [= r [err e]]]] [= [rescue r s f] [pair r s]]]]
  [(fn hol.induct) (hol.auto []) (hol.chain [])])

(hol.theorem ifte-swap
  [! a b d e2 [==> [swap scope [ifte a b d] e2]
    [or [? a2 b2 d2 [and [= e2 [ifte a2 b2 d2]] [swap scope a a2] [swap scope b b2] [swap scope d d2]]]
        [? x [and [= a [prim "absvector?" [exps-cons [local x] no-exps]]] [mem x scope]
                  [swap scope d e2]]]]]]
  [(hol.intros [a b d e2 h]) (hol.forward j swap.cases [h]) (hol.simp-at j []) (hol.drop h)
   (hol.destruct j [j j])
   [cases [(hol.by-cases k [= e2 [ifte a b d]]) (fn hol.left) (hol.exists a) (hol.exists b) (hol.exists d)
           (hol.simp [swap-refl])]
          [(hol.destruct j [j j])
           [cases [(fn hol.left) (hol.auto []) (hol.chain [])]
                  [(fn hol.right) (hol.auto []) (hol.chain [])]]]]])

(hol.theorem trap-swap
  [! a h e2 [==> [swap scope [trap a h] e2]
    [or [= e2 [trap a h]]
        [? x [and [= a [prim "str" [exps-cons [local x] no-exps]]] [mem x scope] [= e2 a]]]]]]
  [(hol.intros [a b e2 h]) (hol.forward j swap.cases [h]) (hol.simp-at j []) (hol.drop h)
   (hol.destruct j [j j])
   [cases [(fn hol.left) (hol.simp [])]
          [(fn hol.right) (hol.auto []) (hol.chain [])]]])

(hol.theorem lockstep-ev
  [==> [port-ok c port] [alike c deeper deeper2] [sealed c full slice]
   [and [! e env e2 s s2
          [==> [swap [dom env] e e2] [fine c e2 [dom env]] [cleans c env] [near c s s2]
             [same c [clean c] [ev port true full deeper e env s]
                               [ev port false slice deeper2 e2 env s2]]]]
        [! es env s s2
          [==> [fines c es [dom env]] [cleans c env] [near c s s2]
             [same c [full-row c [lens es]] [evs port true full deeper es env s]
                                            [evs port false slice deeper2 es env s2]]]]]]
  [(hol.intros [po al se]) (fn hol.induct)
   (cons cases
     [\\ quote
      [(hol.auto [swap-simple])]
      \\ local
      [(hol.auto [swap-simple]) (fn hol.right) (hol.chain [local-good])]
      \\ prim
      (append (start [p es ih env])
        [(hol.destruct fi [f1 f2]) (hol.simp [])
         | (append (after-exps ih es vs [go1 n1])
             [(hol.simp-at go1 [full-row]) (hol.destruct go1 [g1 g2]) (hol.apply prim-same) (hol.simp [])])])
      \\ call
      (append (start [f es ih env])
        [(hol.destruct fi [f1 f2]) (hol.simp [])
         | (append (after-exps ih es vs [go1 n1])
             [(hol.simp-at go1 [full-row]) (hol.chain [enter-same])])])
      \\ appl
      (append (start [a b iha ihb env])
        [(hol.destruct fi [f1 f2]) (hol.simp [])
         | (append (after-exp then-same iha a a env [s s2] f [t t2] [go1 n1])
           (append (after-exp then-same ihb b b env [t t2] v [u u2] [go2 n2])
             [(finish)]))])
      \\ thaw
      (append (start [a iha env])
        [(hol.simp []) | (append (after-exp then-same iha a a env [s s2] f [t t2] [go1 n1])
             [(finish)])])
      \\ ifte
      (cons (hol.intros [a b d iha ihb ihd env | (value *swapped*)])
        [(hol.forward j ifte-swap [sw]) (hol.drop sw) (hol.destruct j [j j])
         [cases
           (append [(hol.destruct j [a2 j]) (hol.destruct j [b2 j]) (hol.destruct j [d2 j])
                    (hol.destruct j [j sw]) (hol.destruct sw [swa sw]) (hol.destruct sw [swb swd])
                    (hol.simp-at fi []) (hol.destruct fi [fa fb]) (hol.destruct fb [fb fd])
                    (hol.rewrite []) (hol.asm-rewrite j) (hol.rewrite [])]
             (append (after-same then-same
                       [same c [clean c] (run-a a env s) (run-b a2 env s2)]
                       [(hol.apply iha) (hol.simp [])] v t t2 [go1 n1])
               [(hol.apply branch-same)
                [cases [(hol.simp [])] [(hol.apply ihb) (hol.simp [])] [(hol.apply ihd) (hol.simp [])]]]))
           [(hol.destruct j [x j]) (hol.destruct j [j sw]) (hol.destruct sw [me swd])
            (hol.forward f scope-lookup [me]) (hol.destruct f [v f])
            (hol.forward cv cleans-lookup [cl f]) (hol.forward pa port-absvector? [po cv])
            (hol.simp []) (hol.apply ihd) (hol.simp [])]]])
      \\ bind
      (append (start [x a b iha ihb env])
        [(hol.destruct fi [f1 f2]) (hol.simp [])
         | (append (after-exp then-same iha a a env [s s2] v [t t2] [go1 n1])
             [(hol.apply ihb) (hol.simp [swap-refl])])])
      \\ lambda
      [(hol.auto [swap-simple])]
      \\ freeze
      [(hol.auto [swap-simple])]
      \\ trap
      (cons (hol.intros [a h iha ihh env | (value *swapped*)])
        [(hol.forward j trap-swap [sw]) (hol.drop sw) (hol.destruct j [j j])
         [cases
           [(hol.simp-at fi []) (hol.destruct fi [fa fh]) (hol.simp [])
            | (append (after-exp catch-same iha a a env [s s2] e [t t2] [go1 n1])
              (append (after-exp then-same ihh h h env [t t2] f [u u2] [go2 n2])
                [(finish)]))]
           [(hol.destruct j [x j]) (hol.destruct j [j sw]) (hol.destruct sw [me e2e])
            (hol.forward f scope-lookup [me]) (hol.destruct f [v f])
            (hol.forward cv cleans-lookup [cl f]) (hol.forward ps port-str [po cv])
            (hol.simp-at fi []) (hol.simp [rescue-nothing]) (hol.apply prim-same) (hol.simp [])]]])
      \\ set
      (append (start [g a iha env])
        [(hol.destruct fi [f1 f2]) (hol.simp [])
         | (append (after-exp then-same iha a a env [s s2] v [t t2] [go1 n1])
             [(hol.simp []) (hol.chain [near-set])])])
      \\ global
      (append (start [g env]) [(hol.simp []) (hol.chain [near-get])])
      \\ match-fail
      [(hol.auto [swap-simple same])]
      \\ no-exps
      [(hol.auto [full-row])]
      \\ exps-cons
      [(hol.intros [e es ihe ihes env s s2 fi cl ne]) (hol.simp-at fi []) (hol.destruct fi [f1 f2])
       (hol.rewrite [])
       | (append (after-exp then-same ihe e e env [s s2] v [t t2] [go1 n1])
         (append (after-same then-same
                   [same c [full-row c [lens es]] [evs port true full deeper es env t]
                                                  [evs port false slice deeper2 es env t2]]
                   [(hol.apply ihes) (hol.simp [])] vs u u2 [go2 n2])
           [(hol.simp-at go2 [full-row]) (hol.auto [full-row])]))]
      ])])

\\ -------------------- every bound on calls --------------------

(hol.theorem alike-start
  [==> [port-ok c port] [sealed c full slice]
    [alike c [lam env e [pair timeout]] [lam env e [pair timeout]]]]
  [(hol.auto [alike])])

(hol.theorem alike-next
  [==> [port-ok c port] [sealed c full slice] [alike c deeper deeper2]
    [alike c [lam env e [ev port true full deeper e env]] [lam env e [ev port false slice deeper2 e env]]]]
  [(hol.intros [po se al]) (hol.simp [alike]) (hol.chain [lockstep-ev])])

(hol.theorem lockstep-alike
  [==> [port-ok c port] [sealed c full slice]
    [! k [alike c [lam env e [eval port true full k e env]] [lam env e [eval port false slice k e env]]]]]
  [(hol.intros [po se]) (fn hol.induct)
   [cases [(hol.simp []) (hol.chain [alike-start alike-next])]
          [(hol.intros [k ih]) (hol.simp []) (hol.chain [alike-next])]]])

(hol.theorem lockstep
  [! k e env e2 s s2
    [==> [port-ok c port] [sealed c full slice]
         [swap [dom env] e e2] [fine c e2 [dom env]] [cleans c env] [near c s s2]
         [same c [clean c] [eval port true full k e env s] [eval port false slice k e2 env s2]]]]
  [(hol.intros [k e env e2 s s2 po se]) (hol.forward al lockstep-alike [po se])
   (hol.simp-at al [alike]) (hol.chain [])])

\\ -------------------- programs --------------------

(hol.theorem agree-facts
  [! c t t2 [==> [agree c t t2]
    [and [! g [==> [shared c g] [= [t g] [t2 g]]]]
         [! g v [==> [shared c g] [= [t g] [some v]] [clean c v]]]
         [! g [==> [assigned c g] [and [shared c g] [~ [= [t g] none]]]]]]]]
  [(hol.intros [c t t2 h]) (hol.simp-at h [agree]) (hol.chain [])])

(hol.theorem agree-extends
  [! c d t t2
    [==> [extends c d] [agree c t t2]
         [! g [==> [assigned d g] [and [shared d g] [~ [= [t g] none]]]]]
         [agree d t t2]]]
  [(hol.intros [c d t t2 x a n]) (hol.forward f extends-facts [x]) (hol.forward b agree-facts [a])
   (hol.have sh [= [shared d] [shared c]] [(hol.chain [])])
   (hol.simp [agree]) (hol.simp-at n []) (hol.auto []) (hol.chain [clean-mono])])

(hol.theorem extends-ready
  [! c rd [==> [! f n [==> [= [ready c f] [some n]] [= [rd f] [some n]]]]
               [extends c [with-ready c rd]]]]
  [(fn hol.induct) (hol.auto [extends]) (hol.chain [])])

(hol.theorem extends-after
  [! c e [extends c [after c e]]]
  [(fn hol.induct) (hol.auto [extends after])])

(hol.theorem port-ok-ready
  [! c rd port [==> [port-ok c port] [port-ok [with-ready c rd] port]]]
  [(fn hol.induct) (hol.auto [port-ok])])
(hol.theorem port-ok-after
  [! c e port [==> [port-ok c port] [port-ok [after c e] port]]]
  [(fn hol.induct) (hol.auto [port-ok after])])

(hol.theorem shared-after
  [! c rd e [and [= [shared [after [with-ready c rd] e]] [shared c]]
                 [= [writes [after [with-ready c rd] e]] [writes c]]
                 [= [shared [with-ready c rd]] [shared c]]
                 [= [writes [with-ready c rd]] [writes c]]
                 [= [assigned [with-ready c rd]] [assigned c]]
                 [= [ready [with-ready c rd]] rd]]]
  [(fn hol.induct) (hol.auto [after])])

\\ After a whole assignment the global has a value.
(hol.theorem ev-sets
  [! e g env s v
    [==> [writes-now e g] [= [fst [ev port full fns deeper e env s]] [ok v]]
         [~ [= [fst [snd [ev port full fns deeper e env s]] g] none]]]]
  [(fn hol.induct) (hol.auto [])
   (hol.cases-on [ev port full fns deeper a2 env s]) (hol.cases-on x) (hol.auto [update])])
(hol.theorem eval-sets
  [! k e g env s v
    [==> [writes-now e g] [= [fst [eval port full fns k e env s]] [ok v]]
         [~ [= [fst [snd [eval port full fns k e env s]] g] none]]]]
  [(fn hol.induct) (hol.auto []) (hol.chain [ev-sets])])

(hol.theorem writes-fine
  [! e c scope g [==> [fine c e scope] [writes-now e g] [writes c g]]]
  [(fn hol.induct) (hol.auto [])])

(hol.theorem near-after
  [! c k e s s2 v
    [==> [! g [==> [writes c g] [shared c g]]] [fine c e nil]
         [= [fst [eval port full fns k e empty-env s]] [ok v]]
         [near c [snd [eval port full fns k e empty-env s]] s2]
         [near [after c e] [snd [eval port full fns k e empty-env s]] s2]]]
  [(hol.intros [c k e s s2 v ws fi ok1 ne]) (hol.forward a near-agree [ne]) (hol.forward b agree-facts [a])
   (hol.have ex [extends c [after c e]] [(hol.chain [extends-after])])
   (hol.have sh [= [shared [after c e]] [shared c]] [(hol.cases-on c) (hol.simp [after])])
   (hol.have as [! g [= [assigned [after c e] g] [or [writes-now e g] [assigned c g]]]]
     [(hol.cases-on c) (hol.simp [after])])
   (hol.have n [! g [==> [assigned [after c e] g]
                 [and [shared [after c e] g]
                      [~ [= [fst [snd [eval port full fns k e empty-env s]] g] none]]]]]
     [(hol.intros [g h]) (hol.simp-at h []) (hol.simp []) (hol.destruct h [h h])
      (hol.chain [writes-fine eval-sets])])
   (hol.have g2 [agree [after c e] [fst [snd [eval port full fns k e empty-env s]]] [fst s2]]
     [(hol.apply-to agree-extends [ex a]) (hol.chain [])])
   (hol.simp-at ne [near]) (hol.simp [near])])

\\ ends-alike: the full run went out, or both end with the same result and the
\\ same world, and nothing was missing.
(hol.define ends-alike
  [[= [ends-alike m m2]
      [or [= [fst m] out]
          [and [= [fst m] [fst m2]] [= [snd [snd m]] [snd [snd m2]]] [~ [= [fst m] stuck]]]]]])

(hol.theorem go-ends
  [! r s r2 s2 f f2
    [==> [same c q [pair r s] [pair r2 s2]]
         [! v [==> [= r [ok v]] [near c s s2] [ends-alike [f v s] [f2 v s2]]]]
         [ends-alike [go r s f] [go r2 s2 f2]]]]
  [(fn hol.induct) (hol.auto [same ends-alike near]) (hol.chain [])])
(hol.theorem then-ends
  [! m m2 f f2
    [==> [same c q m m2]
         [! v [==> [= [fst m] [ok v]] [near c [snd m] [snd m2]]
                   [ends-alike [f v [snd m]] [f2 v [snd m2]]]]]
         [ends-alike [then m f] [then m2 f2]]]]
  [(hol.intros [m m2 f f2]) (hol.cases-on m) (hol.cases-on m2) (hol.auto []) (hol.chain [go-ends])])

(hol.theorem near-sig
  [! c s s2 t [==> [near c s s2] [! g [==> [shared c g] [= [t g] [fst s g]]]]
                   [near c [pair t [snd s]] s2]]]
  [(hol.intros [c s s2 t ne h]) (hol.forward a near-agree [ne]) (hol.forward b agree-facts [a])
   (hol.simp-at ne [near]) (hol.simp [near agree]) (hol.auto []) (hol.chain [])])

(hol.theorem near-ready
  [! d rd s s2
    [==> [! f n [==> [= [ready d f] [some n]] [= [rd f] [some n]]]] [near d s s2]
         [near [with-ready d rd] s s2]]]
  [(hol.intros [d rd s s2 more ne]) (hol.forward ex extends-ready [more])
   (hol.forward a near-agree [ne]) (hol.forward b agree-facts [a])
   (hol.have g [agree [with-ready d rd] [fst s] [fst s2]]
     [(hol.apply-to agree-extends [ex a]) (hol.rewrite [shared-after]) (hol.chain [])])
   (hol.simp-at ne [near]) (hol.simp [near])])

(hol.theorem programs
  [==> [! x t g [==> [shared c g] [= [sg x t g] [t g]]]]
   [! forms defs d s s2
    [==> [= [shared d] [shared c]] [port-ok d port] [! g [==> [writes d g] [shared d g]]]
         [near d s s2] [accept slice forms d defs]
         [ends-alike [run-full port sg k forms defs s] [run-slice port slice k forms s2]]]]]
  [(hol.intros [hsg]) (fn hol.induct)
   [cases
     [(hol.auto [near ends-alike])]
     [(hol.intros [form rest ih defs d s s2 sh po wr ne ac]) (hol.cases-on form)
      [cases
        \\ def
        [(hol.simp-at ac []) (hol.destruct ac [a1 a2]) (hol.simp []) (hol.chain [])]
        \\ sig
        [(hol.simp-at ac []) (hol.simp []) (hol.apply-to ih [sh po wr]) (hol.simp [])
         (hol.chain [near-sig])]
        \\ run
        [(hol.simp-at ac []) (hol.destruct ac [rd ac]) (hol.destruct ac [more ac])
         (hol.destruct ac [se ac]) (hol.destruct ac [fi ac])
         (hol.simp [])
         (hol.have dn [near [with-ready d rd] s s2]
           [(hol.apply-to near-ready [more]) (hol.simp [])])
         (hol.have m [same [with-ready d rd] [clean [with-ready d rd]]
                           [eval port true [look defs] k a1 empty-env s]
                           [eval port false [look slice] k a1 empty-env s2]]
           [(hol.apply lockstep) (hol.simp [swap-refl]) (hol.chain [port-ok-ready])])
         (hol.apply-to then-ends [m]) (hol.intros [v ok1 ne2]) (hol.rewrite [])
         (hol.have shd [= [shared [after [with-ready d rd] a1]] [shared c]] [(hol.simp [shared-after])])
         (hol.apply-to ih [shd])
         [cases
           [(hol.chain [port-ok-ready port-ok-after])]
           [(hol.rewrite [shared-after]) (hol.chain [])]
           [(hol.have ws [! g [==> [writes [with-ready d rd] g] [shared [with-ready d rd] g]]]
              [(hol.rewrite [shared-after]) (hol.chain [])])
            (hol.chain [near-after])]
           [(hol.simp [])]]]]]]])

\\ -------------------- the theorem --------------------

\\ kernel  every function of the full kernel
\\ kept    those in the slice, some of them replaced
(hol.theorem closed-profile
  [==> [port-ok c port] [! g [==> [writes c g] [shared c g]]]
       [! x t g [==> [shared c g] [= [sg x t g] [t g]]]]
       [agree c t t2]
       [accept [append kept [defs-of program]] program c kernel]
       [! k w [==> [~ [= [fst [run-full port sg k program kernel [pair t w]]] out]]
         [? r t3 t4 w2
           [and [= [run-full port sg k program kernel [pair t w]] [pair r [pair t3 w2]]]
                [= [run-slice port [append kept [defs-of program]] k program [pair t2 w]]
                   [pair r [pair t4 w2]]]
                [~ [= r stuck]]]]]]]
  [(hol.intros [po wr hsg ag ac k w no])
   (hol.have ne [near c [pair t w] [pair t2 w]] [(hol.simp [near])])
   (hol.have e [ends-alike [run-full port sg k program kernel [pair t w]]
                           [run-slice port [append kept [defs-of program]] k program [pair t2 w]]]
     [(hol.have rf [= [shared c] [shared c]] [(hol.simp [])])
      (hol.apply-to programs [hsg rf po wr ne ac])])
   (hol.cases-on [run-full port sg k program kernel [pair t w]])
   (hol.cases-on [run-slice port [append kept [defs-of program]] k program [pair t2 w]])
   (hol.cases-on y) (hol.cases-on y_p)
   (hol.auto [ends-alike])])

\\ -------------------- the bound does not matter --------------------

\\ more: unless m ran out of calls, m2 did the same.
(hol.define more [[= [more m m2] [==> [~ [= [fst m] timeout]] [= m2 m]]]])
(hol.define deepens
  [[= [deepens deeper deeper2]
      [! env e s [more [deeper env e s] [deeper2 env e s]]]]])

(hol.theorem more-refl [! m [more m m]] [(hol.simp [more])])
(hol.simp-always [(hol.thm more-refl)])
(hol.theorem go-more
  [! r s r2 s2 f f2
    [==> [more [pair r s] [pair r2 s2]] [! v s [more [f v s] [f2 v s]]]
         [more [go r s f] [go r2 s2 f2]]]]
  [(fn hol.induct) (hol.auto [more])])
(hol.theorem then-more
  [! m m2 f f2
    [==> [more m m2] [! v s [more [f v s] [f2 v s]]] [more [then m f] [then m2 f2]]]]
  [(hol.intros [m m2 f f2]) (hol.cases-on m) (hol.cases-on m2) (hol.simp []) (hol.chain [go-more])])
(hol.theorem rescue-more
  [! r s r2 s2 f f2
    [==> [more [pair r s] [pair r2 s2]] [! v s [more [f v s] [f2 v s]]]
         [more [rescue r s f] [rescue r2 s2 f2]]]]
  [(fn hol.induct) (hol.auto [more])])
(hol.theorem catch-more
  [! m m2 f f2
    [==> [more m m2] [! v s [more [f v s] [f2 v s]]] [more [catch m f] [catch m2 f2]]]]
  [(hol.intros [m m2 f f2]) (hol.cases-on m) (hol.cases-on m2) (hol.simp []) (hol.chain [rescue-more])])

(hol.theorem deepens-use
  [! env e s [==> [deepens deeper deeper2] [more [deeper env e s] [deeper2 env e s]]]]
  [(hol.intros [env e s h]) (hol.simp-at h [deepens]) (hol.simp [])])
(hol.theorem perform-more
  [! a s [==> [deepens deeper deeper2] [more [perform deeper a s] [perform deeper2 a s]]]]
  [(fn hol.induct) (hol.auto []) (hol.chain [deepens-use more-refl])])
(hol.theorem open-frozen-more
  [! f s [==> [deepens deeper deeper2] [more [open-frozen deeper f s] [open-frozen deeper2 f s]]]]
  [(fn hol.induct) (hol.auto []) (hol.chain [deepens-use more-refl])])
(hol.theorem enter-more
  [! d vs s [==> [deepens deeper deeper2] [more [enter deeper d vs s] [enter deeper2 d vs s]]]]
  [(fn hol.induct) (hol.auto []) (hol.chain [deepens-use more-refl])])
(hol.theorem branch-more
  [! v f g f2 g2 s
    [==> [more [f s] [f2 s]] [more [g s] [g2 s]] [more [branch v f g s] [branch v f2 g2 s]]]]
  [(fn hol.induct) (hol.auto []) (hol.cases-on a1) (hol.auto [])])

(hol.theorem ev-more
  [==> [deepens deeper deeper2]
    [and [! e env s [more [ev port full fns deeper e env s] [ev port full fns deeper2 e env s]]]
         [! es env s [more [evs port full fns deeper es env s] [evs port full fns deeper2 es env s]]]]]
  [(hol.intros [d]) (fn hol.induct) (hol.auto [])
   (hol.chain [then-more catch-more perform-more open-frozen-more enter-more branch-more more-refl])])

(hol.theorem start-deepens [! d [deepens [lam env e [pair timeout]] d]] [(hol.simp [deepens more])])
(hol.theorem add-0 [! a [= [+ a 0] a]] [(fn hol.induct) (hol.auto [])])
(hol.theorem add-suc [! a b [= [+ a [suc b]] [suc [+ a b]]]] [(fn hol.induct) (hol.auto [])])
(hol.theorem add-swap [! a b [= [+ a b] [+ b a]]] [(fn hol.induct) (hol.auto [add-0 add-suc])])
(hol.theorem deeper-eval
  [! k j [deepens [lam env e [eval port full fns k e env]] [lam env e [eval port full fns [+ k j] e env]]]]
  [(fn hol.induct)
   [cases
     [(hol.intros [j]) (hol.cases-on j) (hol.simp [deepens]) (hol.chain [ev-more start-deepens])]
     [(hol.intros [k ih j]) (hol.simp [deepens]) (hol.intros [env e s]) (hol.chain [ev-more])]]])

\\ A run that ends gives the same answer with every larger bound, so two
\\ bounds that both let it end give the same answer.
(hol.theorem more-calls
  [! k j e env s [==> [~ [= [fst [eval port full fns k e env s]] timeout]]
                      [= [eval port full fns [+ k j] e env s] [eval port full fns k e env s]]]]
  [(hol.intros [k j e env s h]) (hol.note d (hol.thm deeper-eval)) (hol.simp-at d [deepens more])
   (hol.simp [])])
(hol.theorem one-answer
  [! k j e env s [==> [~ [= [fst [eval port full fns k e env s]] timeout]]
                      [~ [= [fst [eval port full fns j e env s]] timeout]]
                      [= [eval port full fns k e env s] [eval port full fns j e env s]]]]
  [(hol.intros [k j e env s h1 h2])
   (hol.have a [= [eval port full fns [+ k j] e env s] [eval port full fns k e env s]] [(hol.chain [more-calls])])
   (hol.have b [= [eval port full fns [+ j k] e env s] [eval port full fns j e env s]] [(hol.chain [more-calls])])
   (hol.have c [= [+ k j] [+ j k]] [(hol.chain [add-swap])])
   (hol.simp-at a []) (hol.simp [])])
