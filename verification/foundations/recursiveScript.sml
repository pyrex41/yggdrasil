open HolKernel Parse boolLib bossLib listTheory;
val _ = new_theory "recursive";

Theorem closed_append:
  ∀(P : 'a -> bool) xs ys.
    EVERY P xs ∧ EVERY P ys ⇒ EVERY P (APPEND xs ys)
Proof
  gen_tac >> Induct >> simp[EVERY_DEF, APPEND] >> metis_tac[]
QED

val _ = export_theory();
