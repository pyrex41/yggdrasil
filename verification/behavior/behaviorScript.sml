open HolKernel Parse boolLib bossLib listTheory machineTheory;
val _ = new_theory "behavior";

(* Safety is needed only on reachable original states. A transfer certificate
   must cover every possible reply, including those chosen adaptively. *)
Definition inductive_safe_def:
  inductive_safe code idx see keep predOK <=>
   !m. predOK m ==> safe see keep (code m.pc) /\
     !r n. SND (tick code idx F (K F) r m) = SOME n ==> predOK n
End

Definition guarded_def:
  guarded idx see keep predOK m n <=> predOK m /\ paired idx see keep m n
End

Theorem lift_guard:
  OPTREL (paired idx see keep) l r /\
  (!m. l = SOME m ==> predOK m) ==>
    OPTREL (guarded idx see keep predOK) l r
Proof Cases_on `l` >> Cases_on `r` >> simp[guarded_def]
QED

Theorem guarded_step:
  inductive_safe code idx see keep predOK /\ guarded idx see keep predOK m n ==>
  FST (tick code idx F (K F) r m) =
    FST (tick code idx (~see) (\k. ~keep k) r n) /\
  OPTREL (guarded idx see keep predOK)
    (SND (tick code idx F (K F) r m))
    (SND (tick code idx (~see) (\k. ~keep k) r n))
Proof
  metis_tac[guarded_def,inductive_safe_def,lift_guard,SIMP_RULE (srw_ss()) [] lockstep]
QED

Theorem guarded_prefix:
  inductive_safe code idx see keep predOK ==>
  !fuel hist left right. OPTREL (guarded idx see keep predOK) left right ==>
    machine$prefix fuel code idx F (K F) oracle hist left =
    machine$prefix fuel code idx (~see) (\k. ~keep k) oracle hist right
Proof
  strip_tac >> Induct >> simp[prefix_def] >>
  rpt gen_tac >> Cases_on `left` >> Cases_on `right` >> simp[] >>
  strip_tac >>
  `x'.pc = x.pc` by fs[guarded_def,paired_def] >>
  `!reply. FST (tick code idx F (K F) reply x) =
           FST (tick code idx (~see) (\k. ~keep k) reply x') /\
           OPTREL (guarded idx see keep predOK) (SND (tick code idx F (K F) reply x))
             (SND (tick code idx (~see) (\k. ~keep k) reply x'))`
     by metis_tac[guarded_step] >>
  simp[] >> metis_tac[]
QED

(* Prefix families retain silent steps. A finite stopped run has bounded
   length. Infinite silence and infinitely many IO events are distinct. *)
Definition forever_def:
  forever p <=> !n:num. LENGTH (p n) = n
End

Definition eventually_silent_def:
  eventually_silent p <=> forever p /\
     ?n. !m. n <= m ==> EL m (p (SUC m)) = Silent
End

Definition infinite_io_def:
  infinite_io p <=> !n:num. ?m a b. n <= m /\ m < LENGTH (p (SUC m)) /\
    EL m (p (SUC m)) = IO a b
End

Theorem adaptive_behavior:
  inductive_safe code idx see keep predOK /\ guarded idx see keep predOK m n ==>
  (\fuel. machine$prefix fuel code idx F (K F) oracle [] (SOME m)) =
  (\fuel. machine$prefix fuel code idx (~see) (\k. ~keep k) oracle [] (SOME n))
Proof
  strip_tac >> simp[FUN_EQ_THM] >> metis_tac[guarded_prefix,optionTheory.OPTREL_def]
QED

val _ = export_theory();
