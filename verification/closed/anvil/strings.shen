\\ Constants for the strings of a program, and theorems that they differ.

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
