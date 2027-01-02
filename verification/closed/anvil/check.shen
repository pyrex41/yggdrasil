\\ Check a translated program against the rules, and prove the theorem for it.
\\
\\ ../closedCheckScript.sml proves a checker correct and runs it. Here each
\\ program gets a derivation instead: the functions below call the kernel for
\\ every step, so they cannot accept a program that breaks the rules. They need
\\ not be trusted.

\\ -------------------- names --------------------
\\ A program mentions the same few strings many times, so each gets a constant,
\\ such as $shen.app. It is defined as the string it stands for.

(define str-const
  S -> (let N (str-name S)
            _ (if (str-known? N)
                  ok
                  (do (put N closed.string S) (put N closed.def (hol.def N (hol.string-tm S)))))
         N))

(define str-name
  S -> (let N (intern (cn "$" S)) (if (symbol? N) N (text-name S))))

\\ The string is not a symbol, so number it.
(set closed.*texts* 0)
(define text-name
  S -> (trap-error (get S closed.text)
         (/. E (put S closed.text (concat text. (set closed.*texts* (+ 1 (value closed.*texts*))))))))

(define str-known?
  N -> (trap-error (string? (get N closed.string)) (/. E false)))

(define str-tm
  S -> [const (str-const S) string])

\\ Replace the strings in a term by their constants.
(define name-strings
  S -> (str-const S)  where (string? S)
  [X | Xs] -> [(name-strings X) | (name-strings Xs)]
  X -> X)

(define list-of
  Ty [] -> (hol.const-at nil [[[tyvar 'a] Ty]])
  Ty [X | Xs] -> (hol.const-app cons [X (list-of Ty Xs)]))

(define str-list
  Ss -> (list-of string (map (fn str-tm) Ss)))

\\ The names of the full kernel, in parts so that each is a short list.
(define define-names
  _ [] -> []
  K Ss -> (let N (concat kernel-names. K)
               Now (hol.take (least 24 (length Ss)) Ss)
               Def (hol.def N (str-list Now))
            [[N Now Def] | (define-names (+ K 1) (hol.skip (length Now) Ss))]))

(define least
  A B -> (if (< A B) A B))

(set closed.*parts* (define-names 1 (value closed.*names*)))
(define in-parts
  [[N _ _]] -> [mem f N]
  [[N _ _] | Ps] -> [or [mem f N] (in-parts Ps)])
(hol.define in-kernel [[= [in-kernel f] (in-parts (value closed.*parts*))]])
(set closed.*allowed-def*
  (hol.def allowed (list-of [prod string nat]
    (map (/. P (hol.tm [pair (str-tm (hd P)) (hd (tl P))])) (value closed.*prims*)))))
(set closed.*constants-def* (hol.def constants (str-list (value closed.*constants*))))

\\ -------------------- the context of a program --------------------

\\ own     names of the program's functions
\\ w       globals it assigns
\\ rd      functions that can be reached, with their number of arguments
\\ a       globals assigned so far
\\ in-kernel holds of the names of the full kernel. allowed lists the primitives
\\ and constants the globals that every program starts with.

(hol.define known [[= [known own] [lam f [or [mem f own] [in-kernel f]]]]])
(hol.define place
  [[= [place own w rd a]
      [context [known own] [look allowed] [lam g [mem g w]]
               [lam g [or [mem g w] [mem g constants]]]
               [look rd]
               [lam g [or [mem g a] [mem g constants]]]]]])

\\ listed: every function in the table has a known name.
(hol.define listed
  [[= [listed own table] [! f [==> [~ [= [look [: table [list [prod string [prod [list string] exp]]]] f] none]]
                             [known own f]]]]])

\\ row: a function that can be reached is in both systems and obeys the rules.
(hol.define row
  [[= [row c full slice f n]
      [? ps b b2 [and [= [full f] [some [pair ps b]]] [= [slice f] [some [pair ps b2]]]
                      [= [len ps] n] [swap ps b b2] [fine c b2 ps]]]]])

(define rule
  Name S Script -> (hol.theorem Name S Script))

(rule or-assoc [! p q r [= [or [or p q] r] [or p q r]]]
  [(hol.intros [p q r]) (hol.by-cases h p) (hol.simp [])])

\\ --- lists ---
(rule mem-here [! x l [mem x [cons x l]]] [(hol.simp [])])
(rule mem-there [! x y l [==> [mem x l] [mem x [cons y l]]]] [(hol.simp [])])
(rule mem-not-nil [! x [~ [mem x nil]]] [(hol.simp [])])
(rule mem-not-cons [! x y l [==> [~ [= x y]] [~ [mem x l]] [~ [mem x [cons y l]]]]] [(hol.simp [])])
(rule look-here [! x v l [= [look [cons [pair x v] l] x] [some v]]] [(hol.simp [])])
(rule look-there
  [! x y v l r [==> [~ [= x y]] [= [look l x] r] [= [look [cons [pair y v] l] x] r]]]
  [(hol.simp [])])
(rule look-first [! x l l2 v [==> [= [look l x] [some v]] [= [look [append l l2] x] [some v]]]]
  [(hol.simp [look-append])])
(rule look-neither [! x l l2 [==> [= [look l x] none] [= [look l2 x] none] [= [look [append l l2] x] none]]]
  [(hol.simp [look-append])])
(rule not-or [! p q [==> [~ p] [~ q] [~ [or p q]]]] [(hol.simp [])])
(rule in-left [! p q [==> p [or p q]]] [(hol.simp [])])
(rule in-right [! p q [==> q [or p q]]] [(hol.simp [])])
(rule look-all
  [! l k n [==> [all [lam p [q [fst p] [snd p]]] l] [= [look l k] [some n]] [q k n]]]
  [(fn hol.induct) (hol.auto [])])

\\ --- fine, one rule for each construct ---
(define fine-rules
  [] -> ok
  [[Name S] | More] -> (do (rule Name S [(hol.auto [])]) (fine-rules More)))
(fine-rules
  [[fine-plain [! c sc l [==> [lit-ok c l] [fine c [quote l] sc]]]]
   [fine-local [! c sc x [==> [mem x sc] [fine c [local x] sc]]]]
   [fine-prim [! c sc p es n [==> [= [prims c p] [some n]] [= [lens es] n] [fines c es sc] [fine c [prim p es] sc]]]]
   [fine-call [! c sc f es n [==> [= [ready c f] [some n]] [= [lens es] n] [fines c es sc] [fine c [call f es] sc]]]]
   [fine-appl [! c sc a b [==> [fine c a sc] [fine c b sc] [fine c [appl a b] sc]]]]
   [fine-thaw [! c sc a [==> [fine c a sc] [fine c [thaw a] sc]]]]
   [fine-ifte [! c sc a b d [==> [fine c a sc] [fine c b sc] [fine c d sc] [fine c [ifte a b d] sc]]]]
   [fine-bind [! c sc x a b [==> [fine c a sc] [fine c b [cons x sc]] [fine c [bind x a b] sc]]]]
   [fine-lambda [! c sc x b [==> [fine c b [cons x sc]] [fine c [lambda x b] sc]]]]
   [fine-freeze [! c sc a [==> [fine c a sc] [fine c [freeze a] sc]]]]
   [fine-trap [! c sc a b [==> [fine c a sc] [fine c b sc] [fine c [trap a b] sc]]]]
   [fine-set [! c sc g a [==> [writes c g] [fine c a sc] [fine c [set g a] sc]]]]
   [fine-global [! c sc g [==> [assigned c g] [fine c [global g] sc]]]]
   [fine-match-fail [! c sc f [fine c [match-fail f] sc]]]
   [fines-none [! c sc [fines c no-exps sc]]]
   [fines-cons [! c sc e es [==> [fine c e sc] [fines c es sc] [fines c [exps-cons e es] sc]]]]])

(rule swap-refl-all [! sc e [swap sc e e]] [(hol.simp [swap-refl])])
(rule swap-ifte [! sc a b b2 d d2 [==> [swap sc b b2] [swap sc d d2] [swap sc [ifte a b d] [ifte a b2 d2]]]]
  [(hol.chain [swap.rules])])
(rule swap-absvector?
  [! sc x a b b2 [==> [mem x sc] [swap sc b b2]
                      [swap sc [ifte [prim (str-tm "absvector?") [exps-cons [local x] no-exps]] a b] b2]]]
  [(hol.rewrite [(get $absvector? closed.def)]) (hol.chain [swap.rules])])
(rule swap-str
  [! sc x h [==> [mem x sc] [swap sc [trap [prim (str-tm "str") [exps-cons [local x] no-exps]] h]
                                     [prim (str-tm "str") [exps-cons [local x] no-exps]]]]]
  [(hol.rewrite [(get $str closed.def)]) (hol.chain [swap.rules])])

\\ --- what a place allows ---
(rule at-name [! own w rd a f [==> [~ [mem f own]] [~ [in-kernel f]] [lit-ok [place own w rd a] [lsym f]]]]
  [(hol.simp [place known])])
(rule at-prim [! own w rd a p n [==> [= [look allowed p] [some n]] [= [prims [place own w rd a] p] [some n]]]]
  [(hol.simp [place])])
(rule at-ready [! own w rd a p n [==> [= [look rd p] [some n]] [= [ready [place own w rd a] p] [some n]]]]
  [(hol.simp [place])])
(rule at-writes [! own w rd a g [==> [mem g w] [writes [place own w rd a] g]]] [(hol.simp [place])])
(rule at-assigned [! own w rd a g [==> [mem g a] [assigned [place own w rd a] g]]] [(hol.simp [place])])
(rule at-constant [! own w rd a g [==> [mem g constants] [assigned [place own w rd a] g]]] [(hol.simp [place])])
(rule known-own [! own f [==> [mem f own] [known own f]]] [(hol.simp [known])])
(rule known-kernel [! own f [==> [in-kernel f] [known own f]]] [(hol.simp [known])])

(rule listed-nil [! own [listed own nil]] [(hol.simp [listed])])
(rule listed-cons
  [! own f d l [==> [known own f] [listed own l] [listed own [cons [pair f d] l]]]]
  [(hol.intros [own f d l k h]) (hol.simp-at h [listed]) (hol.simp [listed]) (hol.intros [g])
   (hol.by-cases e [= g f]) (hol.auto []) (hol.chain [])])
(rule listed-append
  [! own l l2 [==> [listed own l] [listed own l2] [listed own [append l l2]]]]
  [(hol.intros [own l l2 h k]) (hol.simp-at h [listed]) (hol.simp-at k [listed])
   (hol.simp [listed look-append]) (hol.intros [g]) (hol.cases-on [look l g]) (hol.auto [])
   (hol.chain [])])

\\ --- from one expression to the next ---
(rule extends-more
  [! own w rd new rd2 a [==> [= rd2 [append rd new]] [extends [place own w rd a] [place own w rd2 a]]]]
  [(hol.simp [extends place look-append]) (hol.auto [])])
(rule extends-set
  [! own w rd a g [extends [place own w rd a] [place own w rd [cons g a]]]]
  [(hol.simp [extends place]) (hol.auto [])])
(rule fine-later
  [! c d e sc [==> [extends c d] [fine c e sc] [fine d e sc]]] [(hol.chain [fine-mono])])

(rule rows-none [! c full slice [all [lam p [row c full slice [fst p] [snd p]]] nil]] [(hol.simp [])])
(rule rows-more
  [! c full slice f n l
    [==> [row c full slice f n] [all [lam p [row c full slice [fst p] [snd p]]] l]
         [all [lam p [row c full slice [fst p] [snd p]]] [cons [pair f n] l]]]]
  [(hol.simp [])])
(rule row-intro
  [! c full slice f ps b b2 n
    [==> [= [full f] [some [pair ps b]]] [= [slice f] [some [pair ps b2]]] [= [len ps] n]
         [swap ps b b2] [fine c b2 ps] [row c full slice f n]]]
  [(hol.intros [c full slice f ps b b2 n h1 h2 h3 h4 h5]) (hol.simp [row])
   (hol.exists b) (hol.simp []) (hol.exists b2) (hol.simp [])])

(rule sealed-by-rows
  [! own w rd a full slice
    [==> [listed own full] [listed own slice]
         [all [lam p [row [place own w rd a] [look full] [look slice] [fst p] [snd p]]] rd]
         [sealed [place own w rd a] [look full] [look slice]]]]
  [(hol.intros [own w rd a full slice l1 l2 rs])
   (hol.simp-at l1 [listed]) (hol.simp-at l2 [listed])
   (hol.have nm [= [names [place own w rd a]] [known own]] [(hol.simp [place])])
   (hol.have rr [= [ready [place own w rd a]] [look rd]] [(hol.simp [place])])
   (hol.have rw [! f n [==> [= [look rd f] [some n]] [row [place own w rd a] [look full] [look slice] f n]]]
     [(hol.intros [f n h]) (hol.forward k look-all [rs h]) (hol.simp [])])
   (hol.simp-at rw [row]) (hol.simp [sealed]) (hol.chain [])])

(rule accept-nil [! slice c defs [accept slice nil c defs]] [(hol.simp [])])
(rule accept-def
  [! slice c defs f ps b xs
    [==> [= [look defs f] none] [accept slice xs c [cons [pair f [pair ps b]] defs]]
         [accept slice [cons [def f ps b] xs] c defs]]]
  [(hol.simp [])])
(rule accept-sig
  [! slice c defs x xs [==> [accept slice xs c defs] [accept slice [cons [sig x] xs] c defs]]]
  [(hol.simp [])])
(rule accept-run
  [! slice own w rd new rd2 a defs e xs
    [==> [= rd2 [append rd new]]
         [sealed [place own w rd2 a] [look defs] [look slice]]
         [fine [place own w rd2 a] e nil]
         [accept slice xs [after [place own w rd2 a] e] defs]
         [accept slice [cons [run e] xs] [place own w rd a] defs]]]
  [(hol.intros [slice own w rd new rd2 a defs e xs eq h1 h2 h3]) (hol.rewrite [])
   (hol.exists [look rd2])
   (hol.have e2 [= [with-ready [place own w rd a] [look rd2]] [place own w rd2 a]]
     [(hol.simp [place])])
   (hol.have q [! f n [==> [= [ready [place own w rd a] f] [some n]] [= [look rd2 f] [some n]]]]
     [(hol.drop h1) (hol.drop h2) (hol.drop h3) (hol.drop e2)
      (hol.simp [place look-append]) (hol.auto [])])
   (hol.drop eq) (hol.simp []) (hol.chain [])])
(rule after-set
  [! own w rd a g e [= [after [place own w rd a] [set g e]] [place own w rd [cons g a]]]]
  [(hol.intros [own w rd a g e]) (hol.simp [after place or-assoc])])
(rule after-other
  [! c e [==> [! g [= [writes-now e g] false]] [= [after c e] c]]]
  [(hol.intros [c e h]) (hol.cases-on c) (hol.simp [after])])

\\ The theorem for a program that passes. rest is everything else in the full
\\ kernel. It may be anything that uses only the listed names.
(rule passed
  [! own w slice kernel rest program kept
    [==> [accept slice program [place own w nil nil] [append kernel rest]]
         [= slice [append kept [defs-of program]]]
         [port-ok [place own w nil nil] port]
         [! x t g [==> [or [mem g w] [mem g constants]] [= [sg x t g] [t g]]]]
         [agree [place own w nil nil] t t2]
         [! k w0 [==> [~ [= [fst [run-full port sg k program [append kernel rest] [pair t w0]]] out]]
           [? r t3 t4 w2
             [and [= [run-full port sg k program [append kernel rest] [pair t w0]] [pair r [pair t3 w2]]]
                  [= [run-slice port slice k program [pair t2 w0]] [pair r [pair t4 w2]]]
                  [~ [= r stuck]]]]]]]]
  [(hol.intros [own w slice kernel rest program kept ac sl po hs ag])
   (hol.have sh [= [shared [place own w nil nil]] [lam g [or [mem g w] [mem g constants]]]]
     [(hol.simp [place])])
   (hol.have wr [! g [==> [writes [place own w nil nil] g] [shared [place own w nil nil] g]]]
     [(hol.simp [place])])
   (hol.have hs2 [! x t g [==> [shared [place own w nil nil] g] [= [sg x t g] [t g]]]]
     [(hol.simp [])])
   (hol.simp-at ac []) (hol.asm-rewrite sl) (hol.apply-to closed-profile [po wr hs2 ag ac])])
