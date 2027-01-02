\\ A small port that meets the assumptions, so the theorems are not vacuous.

(hol.define cons-val.eqs
  [[= [cons-val [atom l]] false]
   [= [cons-val [kcons a b]] true]
   [= [cons-val [exn m]] false]
   [= [cons-val [opaque n]] false]
   [= [cons-val [clo env x b]] false]
   [= [cons-val [frz env b]] false]])
(hol.define head-val.eqs
  [[= [head-val [atom l]] [atom l]]
   [= [head-val [kcons a b]] a]
   [= [head-val [exn m]] [exn m]]
   [= [head-val [opaque n]] [opaque n]]
   [= [head-val [clo env x b]] [clo env x b]]
   [= [head-val [frz env b]] [frz env b]]])
(hol.define tail-val.eqs
  [[= [tail-val [atom l]] [atom l]]
   [= [tail-val [kcons a b]] b]
   [= [tail-val [exn m]] [exn m]]
   [= [tail-val [opaque n]] [opaque n]]
   [= [tail-val [clo env x b]] [clo env x b]]
   [= [tail-val [frz env b]] [frz env b]]])
(hol.define first-val.eqs
  [[= [first-val nil] [atom lnil]]
   [= [first-val [cons v vs]] v]])
(hol.define other-vals.eqs
  [[= [other-vals nil] nil]
   [= [other-vals [cons v vs]] vs]])
(hol.define small-port
  (name-strings [[= [small-port p vs w]
      [pair [ok [if [= p "cons"] [kcons [first-val vs] [first-val [other-vals vs]]]
                [if [= p "hd"] [head-val [first-val vs]]
                [if [= p "tl"] [tail-val [first-val vs]]
                [if [= p "cons?"] [atom [lbool [cons-val [first-val vs]]]]
                    [atom [lbool [= [first-val [other-vals vs]] [first-val vs]]]]]]]]] w]]]))
(hol.define same-string [[= [same-string x y] [= y x]]])

(define both-ways
  X Y -> (hol.conj-intro (hol.eqf-intro (differ (str-tm X) (str-tm Y)))
                   (hol.eqf-intro (differ (str-tm Y) (str-tm X)))))
(hol.save names-differ
  (hol.foldl (/. T P (hol.conj-intro (both-ways (hd P) (hd (tl P))) T)) (both-ways "0" "5")
    [["cons" "hd"] ["cons" "tl"] ["cons" "cons?"] ["cons" "="] ["hd" "tl"] ["hd" "cons?"]
     ["hd" "="] ["tl" "cons?"] ["tl" "="] ["cons?" "="]]))

(hol.theorem same-lit-same [! l m [= [same-lit same-string l m] [= [atom m] [atom l]]]]
  [(hol.intros [l m]) (hol.cases-on l) (hol.cases-on m) (hol.auto [same-string])])

(hol.theorem assumptions-hold
  (name-strings [and [list-prims small-port same-string] [same-string "0" "0"] [~ [same-string "0" "5"]]])
  [(hol.simp [list-prims small-port names-differ same-lit-same same-string])])
(output "ASSUMPTIONS HOLD for a small port~%")
