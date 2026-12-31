open HolKernel Parse boolLib bossLib listTheory alistTheory decoderTheory orderedTheory;
val _ = new_theory "structural";

(* Only the second transformation is justified here. Both row sequences
   contain raw byte-list names, ordered parameters and complete syntax. *)
Definition structural_def:
  structural app cert middle reduced dropped <=>
    (app = 1 \/ app = 2) /\
    ?bitmap bs rs.
      cert = [89;71;2;app;1;0;2;1;3;1;2] ++ bitmap /\
      LENGTH bitmap = 739 /\
      kernel_rows middle bs /\ kernel_rows reduced rs /\
      replay_rows bitmap bs rs = SOME dropped
End

Theorem structural_binding:
  structural app cert m r d ==>
    LENGTH cert = 750 /\ EL 3 cert = app
Proof
  rw[structural_def] >> simp[EL]
QED

Theorem structural_unique_application:
  structural app cert m r d /\ structural other cert x y z ==> app = other
Proof metis_tac[structural_binding]
QED

Theorem structural_lookup:
  structural app cert m r d /\ kernel_rows m bs /\ kernel_rows r rs ==>
    LENGTH bs = 739 /\ LENGTH rs + LENGTH d = 739 /\
    !f. ~MEM f d ==> ALOOKUP bs f = ALOOKUP rs f
Proof
  PURE_REWRITE_TAC[structural_def] >> rpt strip_tac >> metis_tac[kernel_rows_unique,witness_sound,witness_lookup]
QED

Theorem no_trailing_bytes:
  structural app cert m r d /\ extra <> [] ==>
    ~structural app (cert ++ extra) m r d
Proof
  strip_tac >> strip_tac >>
  `LENGTH cert = 750 /\ LENGTH (cert ++ extra) = 750` by metis_tac[structural_binding] >>
  Cases_on `extra` >> fs[] >> decide_tac
QED

val _ = export_theory();
