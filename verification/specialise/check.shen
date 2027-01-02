\\ Check one specialised function, and prove the theorem for it.
\\ (specialise.check Name Params Before After Defs), as bundle.py writes it.
\\ Defs are the functions that Before may call, as [Name Params Body].

(define specialise.check
  Name [P] Before After Defs ->
    (let Fns (hol.tm [: fns [string -> [opt [prod [list string] exp]]]])
         Port [var port (run.port-type)]
         F (str-tm Name)
         B (specialise.exp Before)
         B2 (specialise.exp After)
         New (specialise.entry [P] After)
         Fns2 (hol.const-app update [Fns F New])
         Given (map (/. D (hol.r-assume (specialise.defined Fns D))) Defs)
         Given2 [(use update-same [Fns F New] [])
                 | (map (/. D (specialise.still Fns F New D)) (specialise.others Name Defs))]
         Prims (hol.r-eq-mp (hol.thm list-prims) (hol.r-assume (hol.fm [list-prims Port numeq])))
         One (specialise.equal Name Port Fns P B B2 (run.rules [Prims | Given]))
         Two (specialise.equal Name Port Fns2 P B B2 (run.rules [Prims | Given2]))
         N (specialise.most (hd One) (hd Two))
         M (specialise.most (hd (tl One)) (hd (tl Two)))
         Out (use replace [Port (hol.tm [: full bool]) Fns F (str-tm P) B B2 (hol.numeral N) (hol.numeral M)]
                  [(hol.r-assume (specialise.defined Fns [Name [P] Before]))
                   ((hd (tl (tl One))) N M) ((hd (tl (tl Two))) N M)])
         _ (hol.save (concat (intern Name) .specialised) Out)
      (do (output "SPECIALISED ~A (nested calls: ~A before, ~A after)~%" Name N M)
          (map (fn specialise.print-assumed) (hol.thm-hyps Out))
          ok))
  Name Ps _ _ _ -> (error "~A has ~A parameters, and only one is supported" Name (length Ps)))

(define specialise.most
  A B -> (if (> A B) A B))

(define specialise.others
  Name Defs -> (hol.filter-list (/. D (not (= (hd D) Name))) Defs))

\\ A function other than F keeps its definition when F is replaced.
(define specialise.still
  Fns F New [G Ps E] ->
    (use update-other [Fns F New (str-tm G) (specialise.entry Ps E)]
         [(hol.eqf-intro (differ (str-tm G) F)) (hol.r-assume (specialise.defined Fns [G Ps E]))]))

\\ Run both bodies among the functions Table. The result has the extra calls
\\ that each needs, and a function from N and M, which are at least those, to
\\ |- ! k arg s. eval (k + N) b = eval (k + M) b2
(define specialise.equal
  Name Port Table P B B2 SS ->
    (let Run (/. K E (hol.tm [eval Port full Table K E [with (str-tm P) arg empty-env] s]))
         Old (specialise.search SS Run B [0 1 2 4 8 16])
         New (specialise.search SS Run B2 [0 1 2 4 8 16])
         _ (specialise.same Name (hd (tl Old)) (hd (tl New)))
      [(hd Old) (hd New)
       (/. N (/. M (specialise.for-all
         (hol.r-trans (specialise.add Run B N)
           (hol.r-trans (specialise.same Name (specialise.at SS Run B N Old) (specialise.at SS Run B2 M New))
                        (hol.hol-sym (specialise.add Run B2 M)))))))]))

(define specialise.at
  _ _ _ N [N Th] -> Th
  SS Run B N _ -> (run.all SS (Run (specialise.deeper N) B)))

(define specialise.for-all
  Th -> (hol.foldl (/. T V (hol.forall-intro V T)) Th
                   [(hol.tm [: s [prod [string -> [opt val]] 'a]]) (hol.tm [: arg val]) [var k nat]]))

(define specialise.exp
  E -> (hol.tm [: (name-strings E) exp]))

(define specialise.entry
  Ps E -> (hol.const-app pair [(str-list Ps) (specialise.exp E)]))

(define specialise.defined
  Fns [F Ps E] -> (hol.fm [= [Fns (str-tm F)] [some (specialise.entry Ps E)]]))

(define specialise.deeper
  0 -> [var k nat]
  N -> (hol.mk-suc (specialise.deeper (- N 1))))

\\ The first number of extra calls that is enough to run B.
(define specialise.search
  _ _ _ [] -> (error "this may not end: it needs more than 16 nested calls")
  SS Run B [N | Ns] ->
    (let Th (trap-error (run.all SS (Run (specialise.deeper N) B))
              (/. E (if (= (error-to-string E) "more nested calls are needed")
                        again
                        (error (error-to-string E)))))
      (if (= Th again) (specialise.search SS Run B Ns) [N Th])))

\\ |- eval (k + n) b = eval (suc ... k) b
(define specialise.add
  Run B N ->
    (let Same (hol.prove [= [+ k (hol.numeral N)] (specialise.deeper N)] [(hol.simp [add-suc add-0])])
      (hol.beta-thm (hol.hol-ap-term [abs k nat (Run [var k nat] B)] Same))))

(define specialise.same
  Name Old New ->
    (if (hol.alpha-eq? (hol.rhs Old) (hol.rhs New))
        (hol.r-trans Old (hol.hol-sym New))
        (error "~A is not shown to be the same.~%Before: ~A~%After: ~A" Name
               (hol.show (hol.rhs Old)) (hol.show (hol.rhs New)))))

\\ What the theorem assumes: the primitives on lists, the definitions in the
\\ program, and the facts about particular numbers that the proof used. The
\\ last are printed, since somebody has to agree with them.
(define specialise.print-assumed
  [app [app [const list-prims _] _] _] -> ok
  [app [app [const = _] [app [var fns _] _]] _] -> ok
  [app [const ~ _] [app [app [var numeq _] A] B]] ->
    (output "  assumes ~A /= ~A~%" (specialise.text A) (specialise.text B))
  [app [app [var numeq _] A] B] -> (output "  assumes ~A = ~A~%" (specialise.text A) (specialise.text B))
  [app [const ! _] [abs w _ [app [app _ [app [app [app [var port _] Op] As] _]] [app [app _ R] _]]]] ->
    (output "  assumes ~A is ~A~%" [(specialise.text Op) | (specialise.texts As)] (specialise.texts R))
  H -> (error "an unexpected assumption: ~A" (hol.show H)))

(define specialise.text
  [const N _] -> (get N closed.string))

(define specialise.texts
  [app [const lnum _] A] -> (specialise.text A)
  [app [const lbool _] [const B _]] -> B
  [app [app [const cons _] X] Xs] -> [(specialise.texts X) | (specialise.texts Xs)]
  [app _ X] -> (specialise.texts X)
  _ -> [])
