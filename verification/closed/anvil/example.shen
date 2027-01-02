\\ A small port that meets the assumptions, and a real program run on it. It
\\ shows that the theorem is not vacuous, and that the model of KLambda prints
\\ what the program prints. Load p-hello.shen first.

\\ The world is the output so far. out marks what this port does not do.
(hol.define join.eqs
  [[= [join string.end t] t]
   [= [join [string.0 s] t] [string.0 [join s t]]]
   [= [join [string.1 s] t] [string.1 [join s t]]]])
(hol.define print-lit.eqs
  [[= [print-lit [lstr s] w] [pair [ok [atom [lstr s]]] [join w s]]]
   [= [print-lit [lnum s] w] [pair [err [exn "write-string"]] w]]
   [= [print-lit [lsym s] w] [pair [err [exn "write-string"]] w]]
   [= [print-lit [lbool b] w] [pair [err [exn "write-string"]] w]]
   [= [print-lit lnil w] [pair [err [exn "write-string"]] w]]])
(hol.define print-val.eqs
  [[= [print-val [atom l] w] [print-lit l w]]
   [= [print-val [kcons a b] w] [pair [err [exn "write-string"]] w]]
   [= [print-val [exn m] w] [pair [err [exn "write-string"]] w]]
   [= [print-val [opaque n] w] [pair [err [exn "write-string"]] w]]
   [= [print-val [clo env x b] w] [pair [err [exn "write-string"]] w]]
   [= [print-val [frz env b] w] [pair [err [exn "write-string"]] w]]])
(hol.define print-first.eqs
  [[= [print-first nil w] [pair out w]]
   [= [print-first [cons v vs] w] [print-val v w]]])
(hol.define port
  [[= [port p vs w]
      [if [= p "absvector?"] [pair [ok [atom [lbool false]]] w]
      [if [= p "char-stream?"] [pair [ok [atom [lbool true]]] w]
      [if [= p "write-string"] [print-first vs w]
          [pair out w]]]]]])

(hol.theorem print-lit-good [! l w d [good d [clean d] [fst [print-lit l w]]]]
  [(fn hol.induct) (hol.auto [])])
(hol.theorem print-val-good [! v w d [good d [clean d] [fst [print-val v w]]]]
  [(fn hol.induct) (hol.auto [print-lit-good])])
(hol.theorem print-first-good [! vs w d [good d [clean d] [fst [print-first vs w]]]]
  [(fn hol.induct) (hol.auto [print-val-good])])
(hol.theorem port-is-ok
  [! c [port-ok c port]]
  [(hol.rewrite [port-ok port-ok-at port]) (hol.auto [print-first-good])])

(hol.define start
  [[= [start g] [if [= g "*stoutput*"] [some [opaque 1]] [some [atom [lbool false]]]]]])
(hol.theorem start-agrees
  [agree [place nil nil nil nil] start start]
  [(hol.simp [agree place start]) (hol.auto [])])

\\ --- Running hello ---

\\ The constants for its strings, and the bodies of its functions.
(define definitions
  Exp -> [(str-def Exp)]  where (string? Exp)
  [X | Xs] -> (append (definitions X) (definitions Xs))
  _ -> [])
(define str-def
  S -> (get (str-const S) closed.def))

(set hello.*defs*
  (let Last (value closed.*last*)
       Kept (hol.nth 2 Last)
    (append (map (/. F (body-def (hol.nth 1 (body-const (hd F) (hol.nth 2 F))))) Kept)
            (append (definitions Kept) (definitions (hol.nth 3 Last))))))
(define hello-runs
  Run -> (hol.prove [and [= [fst Run] [ok done]] [= [snd [snd Run]] "hello from shaken shenc#10;"]]
           [(hol.simp (append (value hello.*defs*) [port start]))]))

(define hello-program -> (program-tm (map (fn read-form) (hol.nth 3 (value closed.*last*)))))
(define hello-table
  K -> (table-tm (fn-type) (map (/. F (fn-entry (read-fn F))) (hol.nth K (value closed.*last*)))))

(set hello.*full* (hol.tm [run-full port [lam x t t] 4 (hello-program) (hello-table 1) [pair start ""]]))
(set hello.*slice* (hol.tm [run-slice port (hello-table 2) 4 (hello-program) [pair start ""]]))
(hol.save hello-full (hello-runs (value hello.*full*)))
(hol.save hello-slice (hello-runs (value hello.*slice*)))
(if (and (empty? (hol.thm-hyps (hol.thm hello-full))) (empty? (hol.thm-hyps (hol.thm hello-slice))))
    (output "RUNS hello~%")
    (error "hello needs an assumption"))
