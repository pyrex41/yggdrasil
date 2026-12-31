open HolKernel Parse boolLib bossLib listTheory stringTheory;
val _ = new_theory "printer";

(* Shape abstraction for shen.arg->str and shen.iter-list. Visiting both
   children also covers improper tails and overapproximates truncation. *)
Datatype:
  data = Number num | Symbol string | Nil | Cell data data | Vector num
End

Definition plain_data_def:
  (plain_data (Number n) = T) /\
  (plain_data (Symbol s) = T) /\
  (plain_data Nil = T) /\
  (plain_data (Cell x y) = (plain_data x /\ plain_data y)) /\
  (plain_data (Vector a) = F)
End

Inductive visited:
  (!v. visited v v) /\
  (!x y z. visited x z ==> visited (Cell x y) z) /\
  (!x y z. visited y z ==> visited (Cell x y) z)
End

Theorem visit_plain:
  !x y. visited x y ==> plain_data x ==> plain_data y
Proof
  ho_match_mp_tac visited_ind >> simp[plain_data_def]
QED

Theorem no_vector:
  plain_data x ==> !a. ~visited x (Vector a)
Proof
  metis_tac[visit_plain,plain_data_def]
QED

Definition substitute_def:
  (substitute Nil = SOME Nil) /\
  (substitute (Cell x rest) =
    OPTION_MAP (Cell (if x = Symbol "red" then Symbol "blue" else x)) (substitute rest)) /\
  (substitute _ = NONE)
End

Theorem substitute_preserves:
  !x y. plain_data x /\ substitute x = SOME y ==> plain_data y
Proof
  Induct >> simp[plain_data_def,substitute_def] >> rpt gen_tac >>
  BasicProvers.EVERY_CASE_TAC >> fs[] >> rw[] >> fs[plain_data_def] >> metis_tac[]
QED

Theorem substitution_print:
  plain_data x /\ substitute x = SOME y ==> !a. ~visited y (Vector a)
Proof
  metis_tac[no_vector,substitute_preserves]
QED

Definition fib_def:
  fib n = if n < 2 then n else fib (n - 1) + fib (n - 2)
Termination
  WF_REL_TAC `measure I` >> simp[]
End

Theorem fibonacci_print:
  !n a. ~visited (Number (fib n)) (Vector a)
Proof
  metis_tac[plain_data_def,no_vector]
QED

Theorem fixtures:
  fib 20 = 6765 /\
  substitute (Cell (Symbol "red") (Cell (Symbol "green") (Cell (Symbol "red") Nil))) =
    SOME (Cell (Symbol "blue") (Cell (Symbol "green") (Cell (Symbol "blue") Nil))) /\
  visited (Cell (Symbol "red") (Cell (Vector 7) Nil)) (Vector 7)
Proof
  rpt conj_tac >> TRY (metis_tac[visited_rules]) >> EVAL_TAC >> simp[]
QED

val _ = export_theory();
