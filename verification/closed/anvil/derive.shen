\\ Derive the theorem for one program. See the head of check.shen.
\\ (closed.check Label Writes Kernel Kept Program Cert), as programs.py writes it.

(define use
  Name Terms Ths -> (use-each Name (hol.specialise Terms (hol.thm Name)) Ths))

(define use-each
  _ Th [] -> Th
  Name Th [A | As] ->
    (if (hol.alpha-eq? (hd (hol.dest-imp (hol.thm-concl Th))) (hol.thm-concl A))
        (use-each Name (hol.r-mp Th A) As)
        (error "the rule ~A needs ~A, not ~A" Name (hol.show (hd (hol.dest-imp (hol.thm-concl Th))))
               (hol.show (hol.thm-concl A)))))

\\ -------------------- strings --------------------

(define recall
  Key1 Key2 Make -> (trap-error (get Key1 Key2)
                                (/. E (put Key1 Key2 (thaw Make)))))

(define str-of
  [const N _] -> (get N closed.string))

\\ |- ~ (A = B) for two different string constants.
(define differ
  [const A _] [const B _] ->
    (recall A (concat B .differs)
      (freeze (let Fm (hol.mk-eq [const A string] [const B string])
                   Fold (hol.r-mk-comb (hol.hol-ap-term (hol.head-of-eq Fm) (get A closed.def)) (get B closed.def))
                (hol.r-eq-mp (hol.hol-sym (hol.hol-ap-term (hol.not-tm) Fold))
                             (strings-differ (get A closed.string) (get B closed.string)))))))

(define hol.head-of-eq
  [app [app Eq _] _] -> Eq)

(set closed.*s* [var s string])
(set closed.*t* [var t string])

(define byte
  C Rest -> (hol.byte-tm 8 (string->n C) Rest))

(define byte-key
  C -> (concat closed.byte (string->n C)))

(define strings-differ
  "" "" -> (error "the strings are the same")
  "" (@s B Bs) -> (hol.not-sym (strings-differ (@s B Bs) ""))
  (@s A As) "" -> (hol.r-inst [[(value closed.*s*) (hol.string-tm As)]]
                    (recall (byte-key A) end
                      (freeze (hol.prove-fm (hol.mk-not (hol.mk-eq (byte A (value closed.*s*)) (hol.string-tm "")))
                                            [(hol.simp [])]))))
  (@s A As) (@s A Bs) ->
    (hol.r-mp (hol.r-inst [[(value closed.*s*) (hol.string-tm As)] [(value closed.*t*) (hol.string-tm Bs)]]
                (recall (byte-key A) same
                  (freeze (let S (value closed.*s*)
                               T (value closed.*t*)
                            (hol.prove-fm (hol.mk-imp (hol.mk-not (hol.mk-eq S T))
                                                      (hol.mk-not (hol.mk-eq (byte A S) (byte A T))))
                                          [(hol.simp [])])))))
              (strings-differ As Bs))
  (@s A As) (@s B Bs) ->
    (hol.r-inst [[(value closed.*s*) (hol.string-tm As)] [(value closed.*t*) (hol.string-tm Bs)]]
      (recall (byte-key A) (byte-key B)
        (freeze (hol.prove-fm (hol.mk-not (hol.mk-eq (byte A (value closed.*s*)) (byte B (value closed.*t*))))
                              [(hol.simp [])])))))

\\ -------------------- lists and tables --------------------

\\ |- mem X [...], or an error that says What is missing.
(define member
  What X [] -> (error "~A: ~A" What (str-of X))
  What X [X | Ys] -> (use mem-here [X (list-of string Ys)] [])
  What X [Y | Ys] -> (let Th (member What X Ys) (use mem-there [X Y (list-of string Ys)] [Th])))

(define not-member
  X [] -> (use mem-not-nil [X] [])
  X [Y | Ys] -> (use mem-not-cons [X Y (list-of string Ys)] [(differ X Y) (not-member X Ys)]))

\\ A table is a list of [Key Value].
(define table-tm
  Ty Es -> (list-of [prod string Ty] (map (/. E (hol.const-app pair E)) Es)))

(define has?
  X Es -> (hol.some? (/. E (= (hd E) X)) Es))

(define look-in
  What Ty X [] -> (error "~A: ~A" What (str-of X))
  _ Ty X [[X V] | Es] -> (use look-here [X V (table-tm Ty Es)] [])
  What Ty X [[Y V] | Es] ->
    (let Th (look-in What Ty X Es)
      (use look-there [X Y V (table-tm Ty Es) (hol.rhs Th)] [(differ X Y) Th])))

(define look-none
  Ty X [] -> (hol.prove-fm (hol.fm [= [look (table-tm Ty []) X] none]) [(hol.simp [])])
  Ty X [[Y V] | Es] ->
    (let Th (look-none Ty X Es)
      (use look-there [X Y V (table-tm Ty Es) (hol.rhs Th)] [(differ X Y) Th])))

\\ |- f x, from |- f c and |- c = d, and back. Def is the definition of c.
(define unfold-in
  Def F Th -> (hol.r-eq-mp (hol.hol-ap-term F Def) Th))
(define fold-in
  Def F Th -> (hol.r-eq-mp (hol.hol-ap-term F (hol.hol-sym Def)) Th))

(define mem-of
  X -> [app (hol.const-at mem [[[tyvar 'a] string]]) X])

\\ |- in-kernel X = (mem X part1 or mem X part2 or ...)
(define in-kernel-eq
  X -> (hol.r-inst [[[var f string] X]] (hol.thm in-kernel)))

(define known-in-kernel
  X -> (recall (hd (tl X)) in-kernel
         (freeze (hol.r-eq-mp (hol.hol-sym (in-kernel-eq X)) (in-some-part X (value closed.*parts*))))))

(define in-some-part
  X [[N Ss Def] | Ps] ->
    (let Yes (element? (str-of X) Ss)
         Th (if Yes
                (fold-in Def (mem-of X) (member "not a kernel name" X (map (fn str-tm) Ss)))
                (in-some-part X Ps))
      (cases (empty? Ps) Th
             Yes (hol.or-introl Th (parts-tm X Ps))
             true (hol.or-intror (mem-part X N) Th)))
  X [] -> (error "not a kernel name: ~A" (str-of X)))

(define mem-part
  X N -> [app (mem-of X) [const N [list string]]])

(define parts-tm
  X [[N _ _]] -> (mem-part X N)
  X [[N _ _] | Ps] -> (hol.mk-or (mem-part X N) (parts-tm X Ps)))

(define not-in-kernel
  X -> (recall (hd (tl X)) not-in-kernel
         (freeze (hol.r-eq-mp (hol.hol-sym (hol.hol-ap-term (hol.not-tm) (in-kernel-eq X)))
                              (in-no-part X (value closed.*parts*))))))

(define in-no-part
  X [[N Ss Def] | Ps] ->
    (let _ (if (element? (str-of X) Ss) (error "the name of a function is used as a value: ~A" (str-of X)) ok)
         Th (hol.r-eq-mp (hol.hol-sym (hol.hol-ap-term (hol.not-tm) (hol.hol-ap-term (mem-of X) Def)))
                         (not-member X (map (fn str-tm) Ss)))
      (if (empty? Ps) Th (use not-or [(mem-part X N) (parts-tm X Ps)] [Th (in-no-part X Ps)]))))

\\ -------------------- expressions --------------------
\\ A place is [Own W Rd A Ready], with the terms in Own, W and A, the entries
\\ [Name Arity] in Rd, and in Ready the theorem for each about the table.

(define place-args
  [Own W Rd A _] -> [(list-of string Own) (list-of string W) (table-tm nat Rd) (list-of string A)])
(define place-tm
  P -> (hol.app-list (hol.tc place) (place-args P)))
(define set-place
  Own W Rd A -> [Own W Rd A (map (/. E [(hd E) (look-in "" nat (hd E) Rd)]) Rd)])

(define counted
  F Es -> (let Tm (hol.const-app F [Es])
            (hol.conv-thm (hol.simp-conv (hol.simpset []) Tm) Tm)))

(define fine
  P Tm Sc -> (fine-h P (place-tm P) Tm (hd (tl (hol.head Tm))) (hol.args Tm) Sc (list-of string Sc)))

(define fine-h
  P C _ quote [L] _ S -> (use fine-plain [C S L] [(lit-fine P C L)])
  P C _ local [X] Sc S -> (use fine-local [C S X] [(member "unbound variable" X Sc)])
  P C _ prim [F Es] Sc S ->
    (let Th (allowed-prim F)
      (use fine-prim [C S F Es (some-arg (hol.rhs Th))]
           [(use at-prim (append (place-args P) [F (some-arg (hol.rhs Th))]) [Th])
            (same-count F (counted lens Es) (some-arg (hol.rhs Th))) (fines P Es Sc)]))
  P C _ call [F Es] Sc S ->
    (let Th (ready-at F (hol.nth 4 P))
         N (some-arg (hol.rhs Th))
      (use fine-call [C S F Es N]
           [(use at-ready (append (place-args P) [F N]) [Th])
            (same-count F (counted lens Es) N) (fines P Es Sc)]))
  P C _ appl [A B] Sc S -> (use fine-appl [C S A B] [(fine P A Sc) (fine P B Sc)])
  P C _ thaw [A] Sc S -> (use fine-thaw [C S A] [(fine P A Sc)])
  P C _ ifte [A B D] Sc S -> (use fine-ifte [C S A B D] [(fine P A Sc) (fine P B Sc) (fine P D Sc)])
  P C _ bind [X A B] Sc S -> (use fine-bind [C S X A B] [(fine P A Sc) (fine P B [X | Sc])])
  P C _ lambda [X B] Sc S -> (use fine-lambda [C S X B] [(fine P B [X | Sc])])
  P C _ freeze [A] Sc S -> (use fine-freeze [C S A] [(fine P A Sc)])
  P C _ trap [A B] Sc S -> (use fine-trap [C S A B] [(fine P A Sc) (fine P B Sc)])
  P C _ set [G A] Sc S ->
    (use fine-set [C S G A]
         [(use at-writes (append (place-args P) [G]) [(member "assigned but not listed" G (hol.nth 1 P))])
          (fine P A Sc)])
  P C _ global [G] Sc S -> (use fine-global [C S G] [(assigned-at P G)])
  P C _ match-fail [F] Sc S -> (use fine-match-fail [C S F] []))

(define some-arg
  [app _ X] -> X)

(define same-count
  F Th N -> (if (= (hol.rhs Th) N) Th (error "wrong number of arguments for ~A" (str-of F))))

(define fines
  P [const no-exps _] Sc -> (use fines-none [(place-tm P) (list-of string Sc)] [])
  P [app [app _ E] Es] Sc -> (use fines-cons [(place-tm P) (list-of string Sc) E Es] [(fine P E Sc) (fines P Es Sc)]))

(define lit-fine
  P C [app [const lsym _] F] ->
    (let _ (if (element? F (hd P)) (error "the name of a function is used as a value: ~A" (str-of F)) ok)
      (use at-name (append (place-args P) [F]) [(not-member F (hd P)) (not-in-kernel F)]))
  P C L -> (hol.prove-fm (hol.const-app lit-ok [C L]) [(hol.simp [])]))

(define allowed-prim
  F -> (recall (hd (tl F)) allowed
         (freeze (let Def (value closed.*allowed-def*)
                      Th (look-in "a primitive that is not allowed" nat F
                                  (map (/. E [(str-tm (hd E)) (hol.numeral (hd (tl E)))]) (value closed.*prims*)))
                      Look (hol.head (hol.lhs Th))
                   (hol.r-trans (hol.hol-ap-thm (hol.hol-ap-term Look Def) F) Th)))))

(define ready-at
  F [] -> (error "a function that cannot be reached here: ~A" (str-of F))
  F [[F Th] | _] -> Th
  F [_ | Es] -> (ready-at F Es))

(define assigned-at
  P G -> (if (element? G (hol.nth 3 P))
             (use at-assigned (append (place-args P) [G]) [(member "" G (hol.nth 3 P))])
             (use at-constant (append (place-args P) [G])
                  [(fold-in (value closed.*constants-def*) (mem-of G)
                     (member "a global that may have no value" G (map (fn str-tm) (value closed.*constants*))))])))

\\ |- swap Sc E E2
(define swapped
  Sc E E -> (use swap-refl-all [(list-of string Sc) E] [])
  Sc E E2 -> (swapped-h Sc (hd (tl (hol.head E))) (hol.args E) E2))

(define swapped-h
  Sc ifte [[app [app [const prim _] [const $absvector? _]] [app [app _ [app [const local _] X]] _]] A B] E2 ->
    (use swap-absvector? [(list-of string Sc) X A B E2] [(member "unbound variable" X Sc) (swapped Sc B E2)])
  Sc ifte [A B D] [app [app [app [const ifte _] A] B2] D2] ->
    (use swap-ifte [(list-of string Sc) A B B2 D D2] [(swapped Sc B B2) (swapped Sc D D2)])
  Sc trap [[app [app [const prim _] [const $str _]] [app [app _ [app [const local _] X]] _]] H] _ ->
    (use swap-str [(list-of string Sc) X H] [(member "unbound variable" X Sc)])
  _ _ _ _ -> (error "a kernel function was changed"))

\\ -------------------- a program --------------------

\\ A constant for the body of a function: [Const Def].
(define body-const
  Name Exp -> (body-const-h Name Exp 1))

(define body-const-h
  Name Exp K ->
    (let N (concat (concat (str-name Name) .body) K)
         Old (trap-error (get N closed.body) (/. E none))
      (cases (= Old none) (put N closed.body [Exp [const N exp] (hol.def N (hol.tm [: (name-strings Exp) exp]))])
             (= (hd Old) Exp) Old
             true (body-const-h Name Exp (+ K 1)))))

(define fn-type -> [prod [list string] exp])

\\ A function is [NameTm ParamTms [Exp Const Def]].
(define read-fn
  [Name Ps Exp] -> [(str-tm Name) (map (fn str-tm) Ps) (body-const Name Exp)])

(define fn-entry
  [N Ps [_ C _]] -> [N (hol.const-app pair [(list-of string Ps) C])])

(define find-fn
  N [[N | F] | _] -> [N | F]
  N [_ | Fs] -> (find-fn N Fs)
  N [] -> (error "a function is missing: ~A" (str-of N)))

(define closed.check
  Label Writes Kernel Kept Program Cert ->
    (let _ (set closed.*last* [Writes Kernel Kept Program Cert])
         K (map (fn read-fn) Kernel)
         S (map (fn read-fn) Kept)
         Forms (map (fn read-form) Program)
         OwnFns (mapcan (/. F (if (= (hd F) def) [(hd (tl F))] [])) Forms)
         Own (map (fn hd) OwnFns)
         W (map (fn str-tm) Writes)
         Slice (append S OwnFns)
         SliceEs (map (fn fn-entry) Slice)
         Rest [var rest [list [prod string (fn-type)]]]
         OwnTm (list-of string Own)
         ListedRest (hol.r-assume (hol.const-app listed [OwnTm Rest]))
         NotInRest (map (/. N [N (hol.r-assume (hol.fm-in [Rest] [= [look Rest N] none]))]) Own)
         KernelTm (table-tm (fn-type) (map (fn fn-entry) K))
         Base [(hol.const-app append [KernelTm Rest])
               (use listed-append [OwnTm KernelTm Rest] [(listed-all Own (map (fn fn-entry) K)) ListedRest])]
         Env [Own W K Slice (table-tm (fn-type) SliceEs) (listed-all Own SliceEs)
              (map (/. F [(hd F) (look-in "" (fn-type) (hd F) SliceEs)]) Slice)
              Base Rest NotInRest KernelTm]
         Th (accepted Env Forms Cert (set-place Own W [] []) [] [(hd (tl Base))] [])
         ProgTm (program-tm Forms)
         KeptTm (table-tm (fn-type) (map (fn fn-entry) S))
         Eq (hol.prove-fm (hol.fm [= (hol.nth 4 Env) [append KeptTm [defs-of ProgTm]]]) [(hol.simp [])])
         Done (use passed [OwnTm (list-of string W) (hol.nth 4 Env) KernelTm Rest ProgTm KeptTm] [Th Eq])
         Out (hol.disch-list (reverse (hol.thm-hyps Done)) Done)
         _ (if (empty? (hol.thm-hyps Out)) ok (error "~A: an assumption is left" Label))
         _ (hol.save (concat Label .checked) Out)
      (do (output "CHECKED ~A~%" Label) Label)))

(define read-form
  [def Name Ps Exp] -> [def (read-fn [Name Ps Exp])]
  [run Exp] -> [run (hol.tm [: (name-strings Exp) exp])]
  [sig Name] -> [sig (str-tm Name)])

(define form-tm
  [def [N Ps [_ C _]]] -> (hol.const-app def [N (list-of string Ps) C])
  [run E] -> (hol.const-app run [E])
  [sig N] -> (hol.const-app sig [N]))

(define program-tm
  Forms -> (list-of form (map (fn form-tm) Forms)))

(define listed-all
  Own [] -> (use listed-nil [(list-of string Own)] [])
  Own [[N V] | Es] -> (use listed-cons [(list-of string Own) N V (table-tm (fn-type) Es)]
                           [(known-name Own N) (listed-all Own Es)]))

(define known-name
  Own N -> (if (element? N Own)
               (use known-own [(list-of string Own) N] [(member "" N Own)])
               (use known-kernel [(list-of string Own) N] [(known-in-kernel N)])))

\\ |- accept slice forms place defs. Defs holds the program's functions defined
\\ so far. Listed is |- listed own defs. Fines has |- fine place body params for
\\ each function that can be reached.
(define accepted
  Env [] _ P Defs _ _ -> (use accept-nil [(hol.nth 4 Env) (place-tm P) (defs-tm Env Defs)] [])
  Env [[def F] | Forms] Cert P Defs [Listed] Fines ->
    (let N (hd F)
         E (fn-entry F)
         Listed2 (use listed-cons [(list-of string (hd P)) N (hd (tl E)) (defs-tm Env Defs)]
                      [(known-name (hd P) N) Listed])
         Th (accepted Env Forms Cert P [F | Defs] [Listed2] Fines)
      (use accept-def [(hol.nth 4 Env) (place-tm P) (defs-tm Env Defs) N (hd (hol.args (hd (tl E))))
                       (hd (tl (hol.args (hd (tl E))))) (program-tm Forms)]
           [(undefined Env N Defs) Th]))
  Env [[sig X] | Forms] Cert P Defs Ls Fines ->
    (use accept-sig [(hol.nth 4 Env) (place-tm P) (defs-tm Env Defs) X (program-tm Forms)]
         [(accepted Env Forms Cert P Defs Ls Fines)])
  Env [[run E] | Forms] [New | Cert] P Defs [Listed] Fines ->
    (let Rd (hol.nth 2 P)
         NewEs (map (/. S (let F (find-fn (str-tm S) (hol.nth 3 Env))
                            [(hd F) (hol.numeral (length (hd (tl F))))])) New)
         Rd2 (append Rd NewEs)
         P2 (set-place (hd P) (hol.nth 1 P) Rd2 (hol.nth 3 P))
         NewTm (table-tm nat NewEs)
         Rd2Tm (table-tm nat Rd2)
         Grow (hol.prove-fm (hol.fm [= Rd2Tm [append (table-tm nat Rd) NewTm]]) [(hol.simp [])])
         Args (place-args P)
         More (append (hol.take 3 Args) [NewTm Rd2Tm (hol.nth 3 Args)])
         Ext (use extends-more More [Grow])
         Fines2 (append (later Ext P P2 Fines)
                        (map (/. X (fine-body P2 (find-fn (hd X) (hol.nth 3 Env)))) NewEs))
         DefsTm (defs-tm Env Defs)
         Sealed (use sealed-by-rows (append (place-args P2) [DefsTm (hol.nth 4 Env)])
                     [Listed (hol.nth 5 Env) (rows Env P2 Defs DefsTm Rd2 Fines2)])
         Step (after-run E P2 Fines2)
         Th (accepted Env Forms Cert (hd Step) Defs [Listed] (hol.nth 1 Step))
         FormsTm (program-tm Forms)
         Same (hol.hol-ap-thm (hol.hol-ap-term (hol.const-app accept [(hol.nth 4 Env) FormsTm])
                                               (hol.nth 2 Step))
                              DefsTm)
      (use accept-run [(hol.nth 4 Env) | (append More [DefsTm E FormsTm])]
           [Grow Sealed (fine P2 E []) (hol.r-eq-mp (hol.hol-sym Same) Th)]))
  _ _ _ _ _ _ _ -> (error "the list of functions reached does not fit the program"))

\\ The functions of the full system so far: the program's, then the kernel.
(define defs-tm
  Env [] -> (hd (hol.nth 7 Env))
  Env [F | Fs] -> (hol.const-app cons [(hol.const-app pair (fn-entry F)) (defs-tm Env Fs)]))

(define kernel-entries
  Env -> (map (fn fn-entry) (hol.nth 2 Env)))

(define undefined
  Env N [] -> (use look-neither [N (hol.nth 10 Env) (hol.nth 8 Env)]
                   [(look-none (fn-type) N (kernel-entries Env)) (ready-at N (hol.nth 9 Env))])
  Env N [F | Fs] -> (let Th (undefined Env N Fs)
                      (use look-there [N (hd F) (hd (tl (fn-entry F))) (defs-tm Env Fs) (hol.rhs Th)]
                           [(differ N (hd F)) Th])))

\\ |- look defs N = some (params, body)
(define look-full
  Env N [] -> (let Th (look-in "a function that is not defined yet" (fn-type) N (kernel-entries Env))
                (use look-first [N (hol.nth 10 Env) (hol.nth 8 Env) (some-arg (hol.rhs Th))] [Th]))
  Env N [[N | F] | Fs] -> (use look-here [N (hd (tl (fn-entry [N | F]))) (defs-tm Env Fs)] [])
  Env N [F | Fs] -> (let Th (look-full Env N Fs)
                      (use look-there [N (hd F) (hd (tl (fn-entry F))) (defs-tm Env Fs) (hol.rhs Th)]
                           [(differ N (hd F)) Th])))

(define later
  _ _ _ [] -> []
  Ext P P2 [[N Th] | Fs] ->
    (let As (hol.args (hol.thm-concl Th))
      [[N (use fine-later [(hd As) (place-tm P2) (hol.nth 1 As) (hol.nth 2 As)] [Ext Th])]
       | (later Ext P P2 Fs)]))

(define fine-body
  P [N Ps [_ _ Def]] ->
    (let Th (fine P (hol.rhs Def) Ps)
         Eq (hol.hol-ap-thm (hol.hol-ap-term (hol.const-app fine [(place-tm P)]) Def) (list-of string Ps))
      [N (hol.r-eq-mp (hol.hol-sym Eq) Th)]))

(define rows
  Env P Defs DefsTm [] _ ->
    (use rows-none [(place-tm P) (look-tm DefsTm) (look-tm (hol.nth 4 Env))] [])
  Env P Defs DefsTm [[N K] | Rd] Fines ->
    (use rows-more [(place-tm P) (look-tm DefsTm) (look-tm (hol.nth 4 Env)) N K (table-tm nat Rd)]
         [(one-row Env P DefsTm N K (look-full Env N Defs) (ready-at N (hol.nth 6 Env))
                   (ready-at N Fines))
          (rows Env P Defs DefsTm Rd Fines)]))

(define look-tm
  T -> (hol.const-app look [T]))

(define one-row
  Env P DefsTm N K Full Slice Fine ->
    (let D1 (hol.args (some-arg (hol.rhs Full)))
         D2 (hol.args (some-arg (hol.rhs Slice)))
         _ (if (= (hd D1) (hd D2)) ok (error "the parameters of ~A were changed" (str-of N)))
      (use row-intro [(place-tm P) (look-tm DefsTm) (look-tm (hol.nth 4 Env)) N (hd D1) (hol.nth 1 D1) (hol.nth 1 D2) K]
           [Full Slice (same-count N (counted len (hd D1)) K)
            (swapped-bodies (hd D1) (hol.nth 1 D1) (hol.nth 1 D2)) Fine])))

(define swapped-bodies
  Ps B B -> (use swap-refl-all [Ps B] [])
  Ps B B2 -> (let Def1 (body-def B)
                  Def2 (body-def B2)
                  Eq (hol.r-mk-comb (hol.hol-ap-term (hol.const-app swap [Ps]) Def1) Def2)
               (hol.r-eq-mp (hol.hol-sym Eq) (swapped (items Ps) (hol.rhs Def1) (hol.rhs Def2)))))

(define body-def
  [const N _] -> (hol.nth 2 (get N closed.body)))

(define items
  [const nil _] -> []
  [app [app _ X] Xs] -> [X | (items Xs)])

\\ [Place Fines Theorem], where the theorem gives the place after E.
(define after-run
  [app [app [const set _] G] B] P Fines ->
    (let P2 [(hd P) (hol.nth 1 P) (hol.nth 2 P) [G | (hol.nth 3 P)] (hol.nth 4 P)]
         Ext (use extends-set (append (place-args P) [G]) [])
      [P2 (later Ext P P2 Fines) (use after-set (append (place-args P) [G B]) [])])
  E P Fines -> [P Fines (use after-other [(place-tm P) E]
                          [(hol.prove-fm (hol.fm [! [g string] [= [writes-now E g] false]]) [(hol.simp [])])])])
