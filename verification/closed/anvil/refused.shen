\\ partial with one thing wrong each time. Load p-partial.shen first.

(set refused.*args* (value closed.*last*))

\\ Part is how the reason must start.
(define refused
  Label Part Kept Program ->
    (let A (value refused.*args*)
         R (trap-error (do (closed.check (concat refused. Label) (hd A) (hol.nth 1 A) Kept Program (hol.nth 4 A))
                           accepted)
                       (/. E (error-to-string E)))
      (cases (= R accepted) (error "~A was accepted" Label)
             (refused.starts? Part R) (output "REFUSED ~A: ~A~%" Label R)
             true (error "~A was refused for the wrong reason: ~A" Label R))))

(define refused.starts?
  "" _ -> true
  (@s C P) (@s C S) -> (refused.starts? P S)
  _ _ -> false)

(define refused.kept -> (hol.nth 2 (value refused.*args*)))
(define refused.program -> (hol.nth 3 (value refused.*args*)))

\\ The program with another body for f.
(define refused.with-f
  Exp -> [[def "f" ["V2"] Exp] | (tl (refused.program))])

(refused missing-function "a function is missing: shen.atom->str"
  (hol.filter-list (/. F (not (= (hd F) "shen.atom->str"))) (refused.kept)) (refused.program))
(refused changed-body "a kernel function was changed"
  (map (/. F (if (= (hd F) "shen.app") [(hd F) (hol.nth 1 F) [local "V7113"]] F)) (refused.kept))
  (refused.program))
(refused changed-parameters "the parameters of shen.app were changed"
  (map (/. F (if (= (hd F) "shen.app") [(hd F) (reverse (hol.nth 1 F)) (hol.nth 2 F)] F)) (refused.kept))
  (refused.program))
(refused call-before-definition "a function that is not defined yet: f"
  (refused.kept) (reverse (refused.program)))
(refused name-as-value "the name of a function is used as a value: hd"
  (refused.kept) (refused.with-f [quote [lsym "hd"]]))
(refused own-name-as-value "the name of a function is used as a value: f"
  (refused.kept) (refused.with-f [quote [lsym "f"]]))
(refused intern "a primitive that is not allowed: intern"
  (refused.kept) (refused.with-f [prim "intern" [exps-cons [local "V2"] no-exps]]))
(refused unassigned-global "a global that may have no value: *memo*"
  (refused.kept) (refused.with-f [global "*memo*"]))
(refused unbound-variable "unbound variable: V3"
  (refused.kept) (refused.with-f [local "V3"]))
(refused wrong-arguments "wrong number of arguments for f"
  (refused.kept) (refused.with-f [call "f" no-exps]))
