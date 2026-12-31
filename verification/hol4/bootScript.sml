open HolKernel Parse boolLib bossLib listTheory;
val _ = new_theory "boot";

(* Finite ordered literal writes and visible reads. The continuation
   observes the final store only through the selected locations. *)
Datatype:
  cmd = Write num num | Read num
End

Definition exec_def:
  (exec [] s out = MAP s out) /\
  (exec (Write k v::xs) s out = exec xs (\j. if j = k then v else s j) out) /\
  (exec (Read k::xs) s out = s k :: exec xs s out)
End

Definition live_def:
  (live [] out k <=> MEM k out) /\
  (live (Read j::xs) out k <=> k = j \/ live xs out k) /\
  (live (Write j v::xs) out k <=> k <> j /\ live xs out k)
End

Definition trim_def:
  (trim [] out = []) /\
  (trim (Read k::xs) out = Read k :: trim xs out) /\
  (trim (Write k v::xs) out =
     if live xs out k then Write k v :: trim xs out else trim xs out)
End

Theorem ordered_literal_writes:
  !xs s t. (!k. live xs out k ==> s k = t k) ==>
    exec xs s out = exec (trim xs out) t out
Proof
  Induct >> simp[exec_def,trim_def,live_def,MAP_EQ_f] >>
  Cases >> simp[exec_def,trim_def,live_def] >>
  rw[exec_def] >> TRY (first_x_assum irule >> rw[] >> NO_TAC) >>
  fs[] >> metis_tac[]
QED

Theorem intervening_read:
  trim [Write 1 7; Read 1; Write 1 8] [1] =
     [Write 1 7; Read 1; Write 1 8] /\
  trim [Write 1 7; Write 1 8] [1] = [Write 1 8]
Proof
  EVAL_TAC
QED

(* A checker can retain unnecessary writes. Only drop needs a premise. *)
Datatype:
  decision = Observe | Keep | Drop
End

Inductive replay:
  (!out. replay [] [] [] out) /\
  (!xs ys ds out k. replay xs ys ds out ==>
     replay (Read k::xs) (Read k::ys) (Observe::ds) out) /\
  (!xs ys ds out k v. replay xs ys ds out ==>
     replay (Write k v::xs) (Write k v::ys) (Keep::ds) out) /\
  (!xs ys ds out k v. ~live xs out k /\ replay xs ys ds out ==>
     replay (Write k v::xs) ys (Drop::ds) out)
End

Theorem replay_preserves_observations:
  !xs ys ds out. replay xs ys ds out ==>
    !s. exec xs s out = exec ys s out
Proof
  ho_match_mp_tac replay_ind >> simp[exec_def] >> rpt strip_tac >>
  `exec xs (\j. if j = k then v else s j) out = exec xs s out` suffices_by metis_tac[] >>
  irule EQ_TRANS >> qexists_tac `exec (trim xs out) s out` >>
  conj_tac >- (irule ordered_literal_writes >> rw[] >> metis_tac[]) >>
  metis_tac[ordered_literal_writes]
QED

val _ = export_theory();
