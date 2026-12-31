open HolKernel Parse boolLib bossLib;
val _ = new_theory "deletion";

(* One argument, direct recursive calls, constants and branching. *)
Datatype:
  term = Arg | Lit num | Call num term | Zero term term term
End

Definition closed_def:
  (closed keep Arg = T) /\
  (closed keep (Lit n) = T) /\
  (closed keep (Call f a) = (keep f /\ closed keep a)) /\
  (closed keep (Zero c a b) = (closed keep c /\ closed keep a /\ closed keep b))
End

Definition accept_def:
  accept keep src dst root <=>
    closed keep root /\
    !f. keep f ==> dst f = src f /\ closed keep (src f)
End

Definition run_def:
  (run 0 env x t = NONE) /\
  (run (SUC n) env x t =
    case t of
      Arg => SOME x
    | Lit k => SOME k
    | Call f a => OPTION_BIND (run n env x a) (\v. run n env v (env f))
    | Zero c a b => OPTION_BIND (run n env x c)
        (\v. run n env x (if v = 0 then a else b)))
End

Theorem simulation:
  (!f. keep f ==> dst f = src f /\ closed keep (src f)) ==>
  !n root x. closed keep root ==>
    run n src x root = run n dst x root
Proof
  strip_tac >> Induct >> simp[run_def] >>
  rpt gen_tac >> Cases_on `root` >>
  simp[closed_def] >> strip_tac >> simp[] >>
  AP_TERM_TAC >> ABS_TAC >> TRY IF_CASES_TAC >> metis_tac[]
QED

Theorem preservation:
  accept keep src dst root ==>
    !n x. run n src x root = run n dst x root
Proof
  metis_tac[simulation,accept_def]
QED
val _ = export_theory();
