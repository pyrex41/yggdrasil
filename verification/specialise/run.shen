\\ Run a function in the model with an unknown argument, by derived rules.
\\ The code here need not be trusted: every step is a theorem of the kernel.
\\
\\ A computation ends up as one of
\\   [pair r s]                 a result and a state
\\   [go r s [lam v s1 ...]]    a primitive whose result r is not known, and
\\                              what follows it
\\   [choose v x y s]           a test whose outcome is not known
\\ Two functions whose computations are the same term are equivalent.

\\ -------------------- what is assumed of the primitives --------------------
\\ numeq says which numerals are equal. What a proof needs to know about
\\ particular numbers becomes an assumption of its theorem.
(hol.define same-num.eqs
  [[= [same-num numeq n [lnum m]] [numeq n m]]
   [= [same-num numeq n [lstr x]] false]
   [= [same-num numeq n [lbool x]] false]
   [= [same-num numeq n lnil] false]
   [= [same-num numeq n [lsym x]] false]])
(hol.define same-lit.eqs
  [[= [same-lit numeq [lnum n] l] [same-num numeq n l]]
   [= [same-lit numeq [lstr x] l] [= l [lstr x]]]
   [= [same-lit numeq [lbool x] l] [= l [lbool x]]]
   [= [same-lit numeq lnil l] [= l lnil]]
   [= [same-lit numeq [lsym x] l] [= l [lsym x]]]])

(hol.define list-prims
  (name-strings [[= [list-prims port numeq]
      [and [! a b w [= [port "cons" [cons a [cons b nil]] w] [pair [ok [kcons a b]] w]]]
           [! a b w [= [port "hd" [cons [kcons a b] nil] w] [pair [ok a] w]]]
           [! a b w [= [port "tl" [cons [kcons a b] nil] w] [pair [ok b] w]]]
           [! a b w [= [port "cons?" [cons [kcons a b] nil] w] [pair [ok [atom [lbool true]]] w]]]
           [! l w [= [port "cons?" [cons [atom l] nil] w] [pair [ok [atom [lbool false]]] w]]]
           [! l m w [= [port "=" [cons [atom l] [cons [atom m] nil]] w]
                       [pair [ok [atom [lbool [same-lit numeq l m]]]] w]]]
           [! l a b w [= [port "=" [cons [atom l] [cons [kcons a b] nil]] w]
                         [pair [ok [atom [lbool false]]] w]]]
           [! l a b w [= [port "=" [cons [kcons a b] [cons [atom l] nil]] w]
                         [pair [ok [atom [lbool false]]] w]]]]]]))

\\ -------------------- rules for computations --------------------
(hol.define below.eqs
  [[= [below port full fns 0] [lam env b s [pair timeout s]]]
   [= [below port full fns [suc k]] [lam env b [eval port full fns k b env]]]])
(hol.theorem eval-ev
  [! k b env s [= [eval port full fns k b env s] [ev port full fns [below port full fns k] b env s]]]
  [(fn hol.induct) (hol.auto [])])
(hol.theorem below-use
  [! k b env s [= [below port full fns [suc k] env b s] [eval port full fns k b env s]]]
  [(hol.simp [])])

(hol.define choose [[= [choose v x y s] [branch v [lam z x] [lam z y] s]]])
(hol.theorem branch-choose [! v f g s [= [branch v f g s] [choose v [f s] [g s] s]]]
  [(fn hol.induct) (hol.auto [choose]) (hol.cases-on a1) (hol.auto [])])
(hol.theorem choose-known
  [! b x y s [= [choose [atom [lbool b]] x y s] [if b x y]]]
  [(hol.simp [choose])])
(hol.theorem then-choose
  [! v x y s f [= [then [choose v x y s] f] [choose v [then x f] [then y f] s]]]
  [(fn hol.induct) (hol.auto [choose]) (hol.cases-on a1) (hol.auto [])])
(hol.theorem then-go
  [! r s f g [= [then [go r s f] g] [go r s [lam v s1 [then [f v s1] g]]]]]
  [(fn hol.induct) (hol.auto [])])
(hol.theorem then-pair
  [! r s f [= [then [pair r s] f] [go r s [lam v s1 [f v s1]]]]]
  [(hol.simp [])])
(hol.theorem go-end [! r s [= [go r s [lam v s1 [pair [ok v] s1]]] [pair r s]]]
  [(fn hol.induct) (hol.auto [])])

\\ -------------------- steps --------------------
\\ A conversion takes a term t and gives |- t = t', or the symbol same.

\\ Rules for computations go before the definitions they replace.
(define run.rules
  Facts -> (hol.simpset (append (map (fn hol.thm)
                                     [eval-ev below-use branch-choose choose-known then-choose then-go
                                      then-pair go-end])
                                Facts)))

(define run.root
  SS Tm -> (let Th (run.known Tm) (if (= Th same) (hol.simp-root SS Tm) Th)))

(define run.known
  [app [app [const = _] [const A string]] [const B string]] ->
    (hol.eqf-intro (differ [const A string] [const B string]))
    where (and (not (= A B)) (str-known? A) (str-known? B))
  [app [app [var numeq _] [const A _]] [const B _]] ->
    (run.same-number (run.number A) (run.number B) [const A string] [const B string])
    where (and (run.numeral? A) (run.numeral? B))
  [app [app [app [var port _] [const P _]] Vs] W] ->
    (run.arithmetic (get P closed.string) (run.two-numbers Vs) P Vs W)
    where (not (empty? (run.two-numbers Vs)))
  _ -> same)

\\ --- Numbers ---
\\ Facts about particular numbers are worked out here and assumed, so they show
\\ among the hypotheses of the theorem. Only integers in their usual form count.
(define run.numeral?
  N -> (and (str-known? N)
            (trap-error (= (str (run.number N)) (get N closed.string)) (/. E false))))

(define run.number
  N -> (let X (hd (read-from-string (get N closed.string)))
         (if (integer? X) X (error "not an integer"))))

(define run.same-number
  X X A B -> (hol.hol-eqt-intro (hol.r-assume (hol.fm [[: numeq [string -> string -> bool]] A B])))
  X Y A B -> (hol.eqf-intro (hol.r-assume (hol.fm [~ [[: numeq [string -> string -> bool]] A B]]))))

(define run.two-numbers
  [app [app _ [app [const atom _] [app [const lnum _] [const A _]]]]
       [app [app _ [app [const atom _] [app [const lnum _] [const B _]]]] [const nil _]]] ->
    [(run.number A) (run.number B)]
    where (and (run.numeral? A) (run.numeral? B))
  _ -> [])

(define run.arithmetic
  Op [X Y] P Vs W ->
    (let R (run.compute Op X Y)
      (if (= R none)
          same
          (let Lit (if (boolean? R) [lbool R] [lnum (str-tm (str R))])
               Port [var port (run.port-type)]
               Fact (hol.fm [! w [= [Port [const P string] Vs w] [pair [ok [atom Lit]] w]]])
            (hol.forall-elim W (hol.r-assume Fact))))))

(define run.port-type
  -> [fun string [fun [list val] [fun [tyvar 'a] [prod [res val] [tyvar 'a]]]]])

(define run.compute
  "+" X Y -> (+ X Y)
  "-" X Y -> (- X Y)
  "*" X Y -> (* X Y)
  "<" X Y -> (< X Y)
  ">" X Y -> (> X Y)
  "<=" X Y -> (<= X Y)
  ">=" X Y -> (>= X Y)
  _ _ _ -> none)

\\ --- Full simplification, for values, states and environments ---
(define run.full
  SS Tm -> (let Th1 (run.parts SS Tm)
                Tm1 (hol.after Th1 Tm)
                Th2 (run.root SS Tm1)
             (if (= Th2 same)
                 Th1
                 (hol.then-conv (hol.then-conv Th1 Th2) (run.full SS (hol.rhs Th2))))))

(define run.parts
  SS [app F X] -> (hol.comb (run.full SS F) (run.full SS X) F X)
  SS [abs N Ty B] -> (hol.simp-abs SS N Ty B (fn run.full))
  _ _ -> same)

\\ --- Running ---
\\ Steps are taken outside first, and an argument is looked at only when it
\\ decides what happens next. So code that is not reached is left alone.
(define run.steps
  SS Tm -> (let Before (run.look SS Tm (run.first (hol.head Tm)))
                Th (if (= Before same) (run.root SS Tm) Before)
                Th2 (if (= Th same) (run.look SS Tm (run.needs (hol.head Tm))) Th)
             (cases (not (= Th2 same)) (hol.then-conv Th2 (run.steps SS (hol.rhs Th2)))
                    (= (hol.head-name Tm) below) (error "more nested calls are needed")
                    true same)))

\\ A step can copy these, so they are simplified before it.
(define run.first
  [const below _] -> [[5 run.full] [7 run.full]]
  [const go _] -> [[1 run.full] [2 run.full]]
  [const rescue _] -> [[1 run.full] [2 run.full]]
  _ -> [])

(define run.needs
  [abs _ _ _] -> [[0 run.steps]]
  [const ev _] -> [[5 run.full]]
  [const then _] -> [[1 run.steps]]
  [const catch _] -> [[1 run.steps]]
  [const choose _] -> [[1 run.full] [4 run.full]]
  [const cond _] -> [[1 run.full]]
  [const enter _] -> [[2 run.full] [3 run.full]]
  [const perform _] -> [[2 run.full]]
  [const open-frozen _] -> [[2 run.full]]
  _ -> [])

\\ Convert the first listed argument that changes.
(define run.look
  _ _ [] -> same
  SS Tm [[I Conv] | Rest] ->
    (let Th (run.at-arg SS Tm I (length (hol.args Tm)) (fn Conv))
      (if (= Th same) (run.look SS Tm Rest) Th)))

(define run.at-arg
  SS [app F X] 0 1 Conv -> same
  SS [app F X] 0 N Conv -> (hol.comb (Conv SS F) same F X)
  SS [app F X] N N Conv -> (hol.comb same (Conv SS X) F X)
  SS [app F X] I N Conv -> (hol.comb (run.at-arg SS F I (- N 1) Conv) same F X)  where (< I N)
  _ _ _ _ _ -> same)

\\ --- To the end, on every path ---
(define run.all
  SS Tm -> (let Th (run.steps SS Tm)
                Th2 (hol.then-conv Th (run.rest SS (hol.after Th Tm)))
                End (run.root SS (hol.after Th2 Tm))
             (hol.then-conv Th2 End)))

(define run.rest
  SS Tm -> (run.rest-h SS Tm (hol.head Tm)))

(define run.rest-h
  SS Tm [const pair _] -> (run.full SS Tm)
  SS Tm [const go _] -> (run.at-arg SS Tm 3 3 (fn run.after))
  SS Tm [const choose _] ->
    (let Th (run.at-arg SS Tm 2 4 (fn run.all))
      (hol.then-conv Th (run.at-arg SS (hol.after Th Tm) 3 4 (fn run.all))))
  SS Tm H -> (error "cannot follow ~A" (hol.show Tm)))

\\ What follows a primitive, for any value and state it may leave.
(define run.after
  SS [abs N Ty [abs M Ty2 B]] ->
    (hol.simp-abs SS N Ty [abs M Ty2 B]
      (/. SS2 Tm (hol.simp-abs SS2 (hd (tl Tm)) (hd (tl (tl Tm))) (hd (tl (tl (tl Tm)))) (fn run.all))))
  _ Tm -> (error "cannot follow ~A" (hol.show Tm)))
