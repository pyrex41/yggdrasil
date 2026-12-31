open HolKernel Parse boolLib bossLib listTheory;
val _ = new_theory "signatures";

(* Typed association lists only. Each value is an already constructed
   closure. No theorem here licenses evaluating arbitrary RHS expressions. *)
Definition update_sig_def:
  (update_sig k v [] = [(k,v)]) /\
  (update_sig k v ((h,w)::xs) =
    if k = h then (h,v)::xs else (h,w)::update_sig k v xs)
End

Definition install_def:
  (install table [] = table) /\
  (install table ((k,v)::xs) = install (update_sig k v table) xs)
End

Theorem fresh_key:
  !table. ~MEM k (MAP FST table) ==> update_sig k v table = table ++ [(k,v)]
Proof
  Induct >> simp[update_sig_def] >> Cases_on `h` >> simp[update_sig_def]
QED

Theorem fresh_install:
  !xs table. ALL_DISTINCT (MAP FST (table ++ xs)) ==>
    install table xs = table ++ xs
Proof
  Induct >> simp[install_def] >> Cases_on `h` >> gen_tac >>
  simp[install_def,ALL_DISTINCT_APPEND] >> strip_tac >>
  `~MEM q (MAP FST table)` by metis_tac[] >>
  simp[fresh_key] >> first_x_assum (qspec_then `table ++ [(q,r)]` mp_tac) >>
  simp[ALL_DISTINCT_APPEND] >> metis_tac[]
QED

(* The continuation sees a signature store and the return value of set.
   Other state must already agree. *)
Definition suffix_def:
  suffix xs state cont =
    let t = install [] xs in cont state t t
End

Theorem hidden_suffix:
  (!s table result. cont s table result = cont s [] []) ==>
  suffix xs state cont = suffix [] state cont
Proof
  simp[suffix_def,install_def]
QED

Theorem both_observers_distinguish:
  ALL_DISTINCT (MAP FST xs) /\ xs <> [] ==>
  suffix xs state (\s table result. table <> []) /\
  suffix xs state (\s table result. result <> []) /\
  ~suffix [] state (\s table result. table <> []) /\
  ~suffix [] state (\s table result. result <> [])
Proof
  strip_tac >>
  `install [] xs = [] ++ xs` by (irule fresh_install >> simp[]) >>
  simp[suffix_def,install_def]
QED

val _ = export_theory();
