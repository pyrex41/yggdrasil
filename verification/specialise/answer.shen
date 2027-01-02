\\ The answer of a run, without a bound on its nested calls.
\\ Load ../closed/anvil/model.shen and proof.shen first.

(hol.theorem more-trans [! a b c [==> [more a b] [more b c] [more a c]]]
  [(hol.simp [more]) (hol.auto [])])
(hol.theorem more-use [! x y [==> [more x y] [~ [= [fst x] timeout]] [= y x]]]
  [(hol.simp [more])])
(hol.theorem more-eval
  [! k j e env s [more [eval port full fns k e env s] [eval port full fns [+ k j] e env s]]]
  [(hol.intros [k j e env s]) (hol.simp [more]) (hol.chain [more-calls])])

\\ What a call does when at most k calls are left. The call uses one of them.
(hol.define below.eqs
  [[= [below port full fns 0] [lam env b s [pair timeout s]]]
   [= [below port full fns [suc k]] [lam env b [eval port full fns k b env]]]])
(hol.theorem eval-ev
  [! k b env s [= [eval port full fns k b env s] [ev port full fns [below port full fns k] b env s]]]
  [(fn hol.induct) (hol.auto [])])
(hol.theorem more-timeout [! s m [more [pair timeout s] m]] [(hol.simp [more])])
(hol.theorem below-more
  [! k j env b s [more [below port full fns k env b s] [below port full fns [+ k j] env b s]]]
  [(fn hol.induct) (hol.simp []) (hol.chain [more-eval more-timeout])])
(hol.theorem below-deepens
  [! k j [deepens [below port full fns k] [below port full fns [+ k j]]]]
  [(hol.simp [deepens]) (hol.chain [below-more])])

(let P (hol.tm [: p [nat -> bool]])
     K [var k nat]
     Ex (hol.mk-exists k nat [app P K])
  (hol.save chosen (hol.forall-intro P (hol.r-disch Ex
    (hol.beta-thm (hol.exists-select-pred (hol.r-assume Ex)))))))

\\ The answer a run gives with enough calls, or timeout if it never ends.
(hol.define ends
  [[= [ends port full fns env b s k] [~ [= [fst [eval port full fns k b env s]] timeout]]]])
(hol.define answer
  [[= [answer port full fns env b s]
      [if [? k [ends port full fns env b s k]]
          [eval port full fns [@ k [ends port full fns env b s k]] b env s]
          [pair timeout s]]]])

(hol.theorem if-yes [! p x y [==> p [= [if p x y] x]]] [(hol.simp [])])
(hol.theorem if-no [! p x y [==> [~ p] [= [if p x y] y]]] [(hol.simp [])])
(hol.theorem answer-known
  [! env b s [==> [? k [ends port full fns env b s k]]
    [= [answer port full fns env b s]
       [eval port full fns [@ k [ends port full fns env b s k]] b env s]]]]
  [(hol.intros [env b s h]) (hol.rewrite [answer]) (hol.apply if-yes) (hol.chain [])])
(hol.theorem answer-none
  [! env b s [==> [~ [? k [ends port full fns env b s k]]] [= [answer port full fns env b s] [pair timeout s]]]]
  [(hol.intros [env b s h]) (hol.rewrite [answer]) (hol.apply if-no) (hol.chain [])])
(hol.theorem answer-eval
  [! k env b s [more [eval port full fns k b env s] [answer port full fns env b s]]]
  [(hol.intros [k env b s]) (hol.simp [more]) (hol.intros [h])
   (hol.have ex [? k [ends port full fns env b s k]] [(hol.exists k) (hol.simp [ends])])
   (hol.use-theorem c chosen [[lam k [ends port full fns env b s k]]])
   (hol.have e [ends port full fns env b s [@ k [ends port full fns env b s k]]] [(hol.chain [])])
   (hol.use-theorem a answer-known [env b s]) (hol.drop c)
   (hol.have a2 [= [answer port full fns env b s]
                   [eval port full fns [@ k [ends port full fns env b s k]] b env s]] [(hol.chain [])])
   (hol.asm-rewrite a2) (hol.drop a) (hol.drop a2) (hol.drop ex) (hol.simp-at e [ends]) (hol.rewrite [ends])
   (hol.chain [one-answer])])

(hol.theorem answer-below
  [! k env b s [more [below port full fns k env b s] [answer port full fns env b s]]]
  [(fn hol.induct) (hol.simp []) (hol.chain [answer-eval more-timeout])])
(hol.theorem below-deepens-answer
  [! k [deepens [below port full fns k] [answer port full fns]]]
  [(hol.simp [deepens]) (hol.chain [answer-below])])

\\ -------------------- a run that ends uses finitely many calls --------------------
\\ xs is a run with more and more calls allowed. limit x xs: it never changes an
\\ answer once given, and it gives the answer of x, if x has one.
(hol.define limit
  [[= [limit x xs] [and [! k j [more [xs k] [xs [+ k j]]]] [? k [more x [xs k]]]]]])

(hol.theorem limit-same [! x [limit x [lam k x]]] [(hol.simp [limit])])
(hol.theorem limit-answer
  [! env b s [limit [answer port full fns env b s] [lam k [below port full fns k env b s]]]]
  [(hol.intros [env b s]) (hol.simp [limit]) (fn hol.split)
   [cases
     [(hol.chain [below-more])]
     [(hol.by-cases ex [? k [ends port full fns env b s k]])
      [cases
        [(hol.exists [suc [@ k [ends port full fns env b s k]]]) (hol.use-theorem a answer-known [env b s])
         (hol.have a2 [= [answer port full fns env b s]
                         [eval port full fns [@ k [ends port full fns env b s k]] b env s]] [(hol.chain [])])
         (hol.asm-rewrite a2) (hol.rewrite [])]
        [(hol.exists 0) (hol.use-theorem a answer-none [env b s])
         (hol.have a2 [= [answer port full fns env b s] [pair timeout s]] [(hol.chain [])])
         (hol.asm-rewrite a2) (hol.rewrite [more])]]]]])

(hol.theorem limit-go
  [! r s f ys fs [==> [limit [pair r s] ys] [! v s [limit [f v s] [lam k [fs k v s]]]]
                      [? k [more [go r s f] [then [ys k] [fs k]]]]]]
  [(hol.intros [r s f ys fs hx hf]) (hol.simp-at hx [limit]) (hol.destruct hx [up at]) (hol.destruct at [k1 at])
   (hol.cases-on r)
   (let Known [(hol.exists k1) (hol.simp-at at [more]) (hol.simp [])]
     [cases
       [(hol.use-theorem g hf [a1 s]) (hol.drop hf) (hol.simp-at g [limit]) (hol.destruct g [fup fat]) (hol.destruct fat [k2 fat])
        (hol.exists [+ k1 k2])
        (hol.use-theorem u up [k1 k2]) (hol.drop up) (hol.simp-at at [more]) (hol.simp-at u [more])
        (hol.use-theorem w fup [k2 k1]) (hol.drop fup) (hol.use-theorem c add-swap [k1 k2]) (hol.simp-at w []) (hol.simp-at u [])
        (hol.have z [more [f a1 s] [fs [+ k2 k1] a1 s]] [(hol.chain [more-trans])])
        (hol.simp [])]
       Known Known Known [(hol.simp [more])]])])

(hol.theorem limit-up [! x xs k j [==> [limit x xs] [more [xs k] [xs [+ k j]]]]]
  [(hol.simp [limit]) (hol.auto [])])
(hol.theorem limit-then
  [! x f xs fs
    [==> [limit x xs] [! v s [limit [f v s] [lam k [fs k v s]]]]
         [limit [then x f] [lam k [then [xs k] [fs k]]]]]]
  [(hol.intros [x f xs fs hx hf]) (hol.rewrite [limit]) (fn hol.split)
   [cases
     [(hol.intros [k j]) (hol.apply then-more)
      [cases [(hol.chain [limit-up])]
             [(hol.intros [v s]) (hol.use-theorem g hf [v s]) (hol.drop hf)
              (hol.use-theorem u limit-up [[f v s] [lam k [fs k v s]] k j]) (hol.chain [])]]]
     [(hol.cases-on x) (hol.simp-at hx []) (hol.simp []) (hol.apply limit-go) (hol.chain [])]]])

(hol.theorem limit-rescue
  [! r s f ys fs [==> [limit [pair r s] ys] [! v s [limit [f v s] [lam k [fs k v s]]]]
                      [? k [more [rescue r s f] [catch [ys k] [fs k]]]]]]
  [(hol.intros [r s f ys fs hx hf]) (hol.simp-at hx [limit]) (hol.destruct hx [up at]) (hol.destruct at [k1 at])
   (hol.cases-on r)
   (let Known [(hol.exists k1) (hol.simp-at at [more]) (hol.simp [])]
     [cases
       Known [(hol.use-theorem g hf [a1 s]) (hol.drop hf) (hol.simp-at g [limit]) (hol.destruct g [fup fat]) (hol.destruct fat [k2 fat])
        (hol.exists [+ k1 k2])
        (hol.use-theorem u up [k1 k2]) (hol.drop up) (hol.simp-at at [more]) (hol.simp-at u [more])
        (hol.use-theorem w fup [k2 k1]) (hol.drop fup) (hol.use-theorem c add-swap [k1 k2]) (hol.simp-at w []) (hol.simp-at u [])
        (hol.have z [more [f a1 s] [fs [+ k2 k1] a1 s]] [(hol.chain [more-trans])])
        (hol.simp [])]
       Known Known [(hol.simp [more])]])])

(hol.theorem limit-catch
  [! x f xs fs
    [==> [limit x xs] [! v s [limit [f v s] [lam k [fs k v s]]]]
         [limit [catch x f] [lam k [catch [xs k] [fs k]]]]]]
  [(hol.intros [x f xs fs hx hf]) (hol.rewrite [limit]) (fn hol.split)
   [cases
     [(hol.intros [k j]) (hol.apply catch-more)
      [cases [(hol.chain [limit-up])]
             [(hol.intros [v s]) (hol.use-theorem g hf [v s]) (hol.drop hf)
              (hol.use-theorem u limit-up [[f v s] [lam k [fs k v s]] k j]) (hol.chain [])]]]
     [(hol.cases-on x) (hol.simp-at hx []) (hol.simp []) (hol.apply limit-rescue) (hol.chain [])]]])

(hol.theorem limit-branch
  [! v f g s fs gs
    [==> [limit [f s] [lam k [fs k s]]] [limit [g s] [lam k [gs k s]]]
         [limit [branch v f g s] [lam k [branch v [fs k] [gs k] s]]]]]
  [(fn hol.induct) (hol.auto [limit-same]) (hol.cases-on a1) (hol.auto [limit-same])])
(hol.theorem limit-perform
  [! a s [limit [perform [answer port full fns] a s] [lam k [perform [below port full fns k] a s]]]]
  [(fn hol.induct) (hol.auto [limit-same limit-answer])])
(hol.theorem limit-open
  [! f s [limit [open-frozen [answer port full fns] f s] [lam k [open-frozen [below port full fns k] f s]]]]
  [(fn hol.induct) (hol.auto [limit-same limit-answer])])
(hol.theorem limit-enter
  [! d vs s [limit [enter [answer port full fns] d vs s] [lam k [enter [below port full fns k] d vs s]]]]
  [(fn hol.induct) (hol.auto [limit-same limit-answer])])

\\ Apply limit-then to [limit [then x f] [lam k [then xk fk]]], and so on.
(define by-limit
  [As [app [app Near A] [abs K Ty B]]] ->
    (let C (hol.head-name A)
         Name (cases (= C then) limit-then (= C catch) limit-catch true limit-branch)
         Args (limit-args Name (hol.args A) (map (/. X [abs K Ty X]) (hol.args B)))
      ((hol.apply-to (hol.beta-thm (hol.specialise Args (hol.thm Name))) [])
       [As [app [app Near A] [abs K Ty B]]])))
(define limit-args
  limit-branch [V F G S] [_ Fs Gs _] -> [V F G S Fs Gs]
  _ [X F] [Xs Fs] -> [X F Xs Fs])

\\ The same for every part of the run.
(define limit-all
  [As [app [const ! T] [abs N Ty B]]] -> (each-then (hol.intros [(gensym v)]) (fn limit-all) [As [app [const ! T] [abs N Ty B]]])
  [As [app [app Near A] B]] ->
    (if (element? (hol.head-name A) [then catch branch])
        (each-then (fn by-limit) (fn limit-all) [As [app [app Near A] B]])
        ((hol.chain [limit-same limit-answer limit-perform limit-open limit-enter]) [As [app [app Near A] B]])))
(define each-then
  Tac Next G -> (hol.then-all (Tac G) Next))

(hol.theorem limit-ev
  [and [! e env s [limit [ev port full fns [answer port full fns] e env s]
                         [lam k [ev port full fns [below port full fns k] e env s]]]]
       [! es env s [limit [evs port full fns [answer port full fns] es env s]
                          [lam k [evs port full fns [below port full fns k] es env s]]]]]
  [(fn hol.induct) (hol.auto [limit-same]) (fn limit-all)])

\\ One step of the answer, as a program would take it, gives the answer.
(hol.theorem answer-step
  [! e env s [more [ev port full fns [answer port full fns] e env s] [answer port full fns env e s]]]
  [(hol.intros [e env s]) (hol.note l (hol.conj-eliml (hol.thm limit-ev))) (hol.use-theorem l2 l [e env s])
   (hol.drop l) (hol.simp-at l2 [limit]) (hol.destruct l2 [up at]) (hol.destruct at [k at])
   (hol.use-theorem a answer-eval [k env e s]) (hol.simp-at a [eval-ev]) (hol.chain [more-trans])])

(hol.theorem answer-least
  [! env b s y [==> [! k [more [below port full fns k env b s] y]] [more [answer port full fns env b s] y]]]
  [(hol.intros [env b s y h]) (hol.use-theorem l limit-answer [env b s]) (hol.simp-at l [limit])
   (hol.destruct l [up at]) (hol.destruct at [k at]) (hol.use-theorem h2 h [k]) (hol.drop h) (hol.chain [more-trans])])

(hol.theorem answer-timeout
  [! env b s [==> [= [fst [answer port full fns env b s]] timeout]
                  [= [answer port full fns env b s] [pair timeout s]]]]
  [(hol.intros [env b s h]) (hol.by-cases ex [? k [ends port full fns env b s k]])
   [cases
     [(hol.destruct ex [k ex]) (hol.use-theorem a answer-eval [k env b s]) (hol.simp-at ex [ends])
      (hol.simp-at a [more]) (hol.simp-at h [])]
     [(hol.chain [answer-none])]]])

\\ Two runs, each at least as good as the other, have the same answer.
(hol.theorem same-answer
  [! port full fns port2 full2 fns2 env b s env2 b2
    [==> [! k [more [below port full fns k env b s] [answer port2 full2 fns2 env2 b2 s]]]
         [! k [more [below port2 full2 fns2 k env2 b2 s] [answer port full fns env b s]]]
         [= [answer port2 full2 fns2 env2 b2 s] [answer port full fns env b s]]]]
  [(hol.intros [port full fns port2 full2 fns2 env b s env2 b2 h1 h2])
   (hol.have a [more [answer port full fns env b s] [answer port2 full2 fns2 env2 b2 s]] [(hol.chain [answer-least])])
   (hol.have c [more [answer port2 full2 fns2 env2 b2 s] [answer port full fns env b s]] [(hol.chain [answer-least])])
   (hol.drop h1) (hol.drop h2)
   (hol.by-cases t [= [fst [answer port full fns env b s]] timeout])
   [cases
     [(hol.by-cases t2 [= [fst [answer port2 full2 fns2 env2 b2 s]] timeout])
      [cases
        [(hol.use-theorem u answer-timeout [env b s])
         (hol.have v [= [answer port2 full2 fns2 env2 b2 s] [pair timeout s]] [(hol.chain [answer-timeout])])
         (hol.have w [= [answer port full fns env b s] [pair timeout s]] [(hol.chain [answer-timeout])])
         (hol.simp [])]
        [(hol.simp-at c [more]) (hol.simp [])]]]
     [(hol.chain [more-use])]]])
