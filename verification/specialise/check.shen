\\ Check one specialised function, and prove the theorem for it.
\\ (specialise.check Name Params Before After Defs Loops), as bundle.py writes it.
\\ Defs are the functions that either body may call, as [Name Params Body].
\\ Loops says what each function that ANVIL added does, as [F Args New Vars]:
\\ New called with Vars gives what F gives with Args, where Vars occur in Args.
\\ This is only a suggestion, and the proof fails if it is wrong.

(define specialise.check
  Name [P] Before After Defs Loops ->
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
         Arg (hol.tm [: arg val])
         Main [[Arg] [P] [Arg] B [P] [Arg] B2]
         Pairs (/. SS (map (/. L (specialise.loop SS Port Fns Defs L)) Loops))
         Rules (run.rules [Prims | Given])
         Rules2 (run.rules [Prims | Given2])
         There (specialise.by-calls Rules2 Port Fns2 first [Main | (Pairs Rules)])
         Back (specialise.by-calls Rules Port Fns second
                (map (fn specialise.turn) [Main | (Pairs Rules)]))
         Out (use replace [Port (hol.tm [: full bool]) Fns F (str-tm P) B B2]
                  [(hol.r-assume (specialise.defined Fns [Name [P] Before])) There Back])
         _ (hol.save (concat (intern Name) .specialised) Out)
      (do (output "SPECIALISED ~A~A~%" Name
                  (if (empty? Loops) "" (cn " with the loop " (specialise.names Loops))))
          (map (fn specialise.print-assumed) (hol.thm-hyps Out))
          ok))
  Name Ps _ _ _ _ -> (error "~A has ~A parameters, and only one is supported" Name (length Ps)))

(define specialise.names
  [[_ _ New _]] -> New
  [[_ _ New _] | Ls] -> (cn New (cn ", " (specialise.names Ls))))

(define specialise.others
  Name Defs -> (hol.filter-list (/. D (not (= (hd D) Name))) Defs))

\\ A function other than F keeps its definition when F is replaced.
(define specialise.still
  Fns F New [G Ps E] ->
    (use update-other [Fns F New (str-tm G) (specialise.entry Ps E)]
         [(hol.eqf-intro (differ (str-tm G) F)) (hol.r-assume (specialise.defined Fns [G Ps E]))]))

\\ -------------------- pairs of runs --------------------
\\ [Vars Params Args Body Params2 Args2 Body2] is a run of the original and one
\\ of the new code, for any values of Vars.

(define specialise.loop
  SS Port Fns Defs [F Args New Vars] ->
    (let D (specialise.find F Defs)
         D2 (specialise.find New Defs)
         Vs (map (/. V [var (intern (cn "x-" V)) val]) Vars)
         Given (specialise.env Vars Vs)
         Run (hol.tm [evs Port full Fns [answer Port full Fns] (specialise.exps Args) Given s])
         Done (hol.after (run.full SS Run) Run)
      [Vs (hd (tl D)) (specialise.values Args Done) (specialise.exp (hd (tl (tl D))))
          (hd (tl D2)) Vs (specialise.exp (hd (tl (tl D2))))]))

(define specialise.find
  F [[F Ps B] | _] -> [F Ps B]
  F [_ | Ds] -> (specialise.find F Ds)
  F [] -> (error "~A is not defined" F))

(define specialise.exps
  [] -> no-exps
  [E | Es] -> [exps-cons (specialise.exp E) (specialise.exps Es)])

(define specialise.env
  [] [] -> (hol.const-app empty-env [])
  [P | Ps] [V | Vs] -> (hol.const-app with [(str-tm P) V (specialise.env Ps Vs)]))

(define specialise.values
  Args [app [app [const pair _] [app [const ok _] Vs]] _] -> (specialise.items Vs)
  Args Tm -> (error "the arguments of a loop are not values: ~A" (hol.show Tm)))
(define specialise.items
  [const nil _] -> []
  [app [app [const cons _] V] Vs] -> [V | (specialise.items Vs)])

(define specialise.turn
  [Vs Ps As B Ps2 As2 B2] -> [Vs Ps2 As2 B2 Ps As B])

\\ |- ! k arg s. more (below k ... b) (answer ... b2) for the first pair, proved
\\ together with the same for the others by induction on k. Side says which run
\\ of a pair is the original.
(define specialise.by-calls
  SS Port Fns Side Pairs ->
    (let K [var k nat]
         S (hol.tm [: s [prod [string -> [opt val]] 'a]])
         Says (/. N P (specialise.says Port Fns S N P))
         All (/. N (specialise.conj (map (Says N) Pairs)))
         Known (specialise.split (length Pairs) (hol.r-assume (All K)))
         Ih (specialise.zip (/. P Th [[S | (hd P)] (hol.spec-all Th)]) Pairs Known)
         Zero (hol.conj-thms (map (/. P (match.for-all [S | (reverse (hd P))]
                 (match.rule first-call (specialise.start Port Fns S P) []))) Pairs))
         Next (hol.conj-thms (map (/. P (match.for-all [S | (reverse (hd P))]
                 (match.rule next-call (specialise.step Port Fns K S P) [(match.more [SS Ih Side] 64)]))) Pairs))
         Th (match.rule by-calls [[abs k nat (All K)]]
              [(/. G (hol.r-eq-mp (hol.r-refl G) Zero))
               (/. G (hol.r-eq-mp (hol.r-refl G) (hol.forall-intro K (hol.r-disch (All K) Next))))])
      (hol.forall-intro K (hd (specialise.split (length Pairs) (hol.forall-elim K Th))))))

(define specialise.says
  Port Fns S N [Vs Ps As B Ps2 As2 B2] ->
    (hol.foldl (/. T V (hol.mk-forall (hd (tl V)) (hd (tl (tl V))) T))
      (hol.fm [more [below Port full Fns N (specialise.env Ps As) B S]
                    [answer Port full Fns (specialise.env Ps2 As2) B2 S]])
      [S | (reverse Vs)]))

(define specialise.start
  Port Fns S [Vs Ps As B Ps2 As2 B2] ->
    [Port (hol.tm [: full bool]) Fns (specialise.env Ps As) B S
     (hol.tm [answer Port full Fns (specialise.env Ps2 As2) B2 S])])
(define specialise.step
  Port Fns K S [Vs Ps As B Ps2 As2 B2] ->
    [Port (hol.tm [: full bool]) Fns K (specialise.env Ps As) B S (specialise.env Ps2 As2) B2])

(define specialise.conj
  [A] -> A
  [A | As] -> (hol.fm [and A (specialise.conj As)]))
(define specialise.split
  1 Th -> [Th]
  N Th -> [(hol.conj-eliml Th) | (specialise.split (- N 1) (hol.conj-elimr Th))])
(define specialise.zip
  _ [] _ -> []
  F [X | Xs] [Y | Ys] -> [(F X Y) | (specialise.zip F Xs Ys)])

\\ -------------------- terms --------------------
(define specialise.exp
  E -> (hol.tm [: (name-strings E) exp]))

(define specialise.entry
  Ps E -> (hol.const-app pair [(str-list Ps) (specialise.exp E)]))

(define specialise.defined
  Fns [F Ps E] -> (hol.fm [= [Fns (str-tm F)] [some (specialise.entry Ps E)]]))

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
