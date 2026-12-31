open HolKernel Parse boolLib bossLib listTheory alistTheory validationTheory;
val _ = new_theory "ordered";

(* The row payload is the complete byte slice including both LFs. *)
Definition replay_rows_def:
  (replay_rows [] bs rs = if bs = [] /\ rs = [] then SOME [] else NONE) /\
  (replay_rows (opn::w) [] rs = NONE) /\
  (replay_rows (opn::w) ((f,raw)::bs) rs =
    if opn = 75 then
      if rs <> [] /\ HD rs = (f,raw) then replay_rows w bs (TL rs) else NONE
    else if opn = 68 then OPTION_MAP (CONS f) (replay_rows w bs rs)
    else NONE)
End

Theorem witness_sound:
  !w bs rs ds. replay_rows w bs rs = SOME ds ==>
    deletes bs rs ds /\ LENGTH w = LENGTH bs /\
    LENGTH bs = LENGTH rs + LENGTH ds /\ EVERY (\c. c = 75 \/ c = 68) w
Proof
  Induct >- (rw[replay_rows_def] >> fs[] >> metis_tac[deletes_rules]) >>
  Cases_on `bs` >> simp[replay_rows_def] >> Cases_on `h` >>
  Cases_on `rs` >> simp[replay_rows_def] >> rw[] >> fs[] >>
  TRY (first_x_assum drule >> simp[]) >> TRY (metis_tac[deletes_rules])
QED

Theorem witness_lookup:
  replay_rows w bs rs = SOME ds ==>
  !f. ~MEM f ds ==> ALOOKUP bs f = ALOOKUP rs f
Proof
  metis_tac[witness_sound,lookup_outside_drop]
QED

Theorem witness_complete:
  !bs rs ds. deletes bs rs ds ==> ?w. replay_rows w bs rs = SOME ds
Proof
  ho_match_mp_tac deletes_ind >> rw[replay_rows_def] >-
    (qexists_tac `[]` >> simp[replay_rows_def]) >-
    (Cases_on `r` >> qexists_tac `75::w` >> simp[replay_rows_def]) >>
  qexists_tac `68::w` >> simp[replay_rows_def]
QED

val _ = export_theory();
