open HolKernel Parse boolLib bossLib listTheory alistTheory metadataTheory signaturesTheory;
val _ = new_theory "preservation";

Datatype:
  datum = Scalar num | Ref num | Proc num num (num list)
End

Datatype:
  common = <| globals : (num # datum) list;
              signatures : (num # datum) list;
              exports : num list;
              arities : (num # num) list;
              aliases : (num # num) list;
              heap : (num # datum) list;
              streams : (num # num) list;
              handlers : datum list |>
End

Datatype:
  store = <| shared : common; macros : datum list;
             buckets : num -> (num # (num # datum) list) list |>
End

(* Property zero is the lambda slot. All aliases here name one vector.
   Enumeration and native reflection are outside this observation language. *)
Definition boot_state_rel_def:
  boot_state_rel idx see keep s t <=>
    s.shared = t.shared /\ (see ==> s.macros = t.macros) /\
    !k p. keep k \/ p <> 0 ==>
      get_prop idx s.buckets k p = get_prop idx t.buckets k p
End

Theorem observable_lookup_agreement:
  boot_state_rel idx see keep s t /\ (keep k \/ p <> 0) ==>
  get_prop idx s.buckets k p = get_prop idx t.buckets k p
Proof simp[boot_state_rel_def]
QED

Theorem boot_state_composition:
  boot_state_rel idx see keep a b /\ boot_state_rel idx see keep b c ==>
  boot_state_rel idx see keep a c
Proof simp[boot_state_rel_def] >> metis_tac[]
QED

Definition assign_def:
  assign k v s = s with shared := (s.shared with globals := update_sig k v s.shared.globals)
End

Theorem related_store_update:
  boot_state_rel idx see keep s t ==>
  boot_state_rel idx see keep (assign k v s) (assign k v t)
Proof simp[assign_def,boot_state_rel_def] >> metis_tac[]
QED

Definition write_slot_def:
  write_slot idx k p v s = s with buckets := put_prop idx s.buckets k p v
End

Theorem related_property_update:
  boot_state_rel idx see keep s t ==>
  boot_state_rel idx see keep (write_slot idx k p v s) (write_slot idx k p v t)
Proof rw[boot_state_rel_def,write_slot_def,lookup_put] >> metis_tac[]
QED

Theorem related_closure_installation:
  boot_state_rel idx see keep s t ==>
  boot_state_rel idx see keep (write_slot idx k 0 (Proc code ar env) s)
    (if keep k then write_slot idx k 0 (Proc code ar env) t else t)
Proof
  Cases_on `keep k` >> simp[related_property_update] >>
  rw[boot_state_rel_def,write_slot_def,lookup_put] >> metis_tac[]
QED

Theorem macro_elimination:
  boot_state_rel idx F keep s t ==>
  boot_state_rel idx F keep (s with macros := [Proc code 1 []]) (t with macros := [])
Proof simp[boot_state_rel_def]
QED

Theorem distinct_stores:
  !s. let a = s with macros := [Proc 1 1 []]; b = s with macros := [] in
  a <> b /\ boot_state_rel idx F keep a b /\ ~boot_state_rel idx T keep a b
Proof gen_tac >> simp[boot_state_rel_def] >> strip_tac >> pop_assum (mp_tac o AP_TERM “\x:store. x.macros”) >> simp[]
QED

Datatype:
  action = SetGlobal num datum | PutSlot num num datum
         | Install num num num (num list) | Macro num
         | ReadSlot num num | ReadMacros | Fail num
End

Definition step_def:
  (step idx hide cut (SetGlobal k v) s = assign k v s) /\
  (step idx hide cut (PutSlot k p v) s = write_slot idx k p v s) /\
  (step idx hide cut (Install k c ar env) s =
     if cut k then s else write_slot idx k 0 (Proc c ar env) s) /\
  (step idx hide cut (Macro c) s = s with macros := (if hide then [] else [Proc c 1 []])) /\
  (step idx hide cut _ s = s)
End

Definition admitted_def:
  (admitted see keep (ReadSlot k p) <=> keep k \/ p <> 0) /\
  (admitted see keep ReadMacros <=> see) /\
  (admitted see keep _ <=> T)
End

Definition observe_def:
  (observe idx (ReadSlot k p) s = [get_prop idx s.buckets k p]) /\
  (observe idx ReadMacros s = MAP SOME s.macros) /\
  (observe idx _ s = [])
End

Definition run_def:
  (run idx hide cut [] s = ([],NONE,s)) /\
  (run idx hide cut (a::rest) s =
    case a of Fail n => ([],SOME n,s)
    | _ => let (out,err,t) = run idx hide cut rest (step idx hide cut a s)
           in (observe idx a s ++ out,err,t))
End

Theorem step_preserved:
  boot_state_rel idx see keep s t ==>
  boot_state_rel idx see keep (step idx F (K F) a s)
    (step idx (~see) (\k. ~keep k) a t)
Proof
  Cases_on `a` >> simp[step_def,related_store_update,related_property_update] >>
  rw[boot_state_rel_def,write_slot_def,lookup_put] >> metis_tac[]
QED

Theorem read_preserved:
  admitted see keep a /\ boot_state_rel idx see keep s t ==>
  observe idx a s = observe idx a t
Proof
  Cases_on `a` >> simp[admitted_def,observe_def,boot_state_rel_def] >> metis_tac[]
QED

Theorem boot_continuation_preserved:
  !xs s t. EVERY (admitted see keep) xs /\ boot_state_rel idx see keep s t ==>
    ?out err u v. run idx F (K F) xs s = (out,err,u) /\
      run idx (~see) (\k. ~keep k) xs t = (out,err,v) /\ boot_state_rel idx see keep u v
Proof
  Induct >> simp[run_def] >> rpt strip_tac >>
  drule step_preserved >> disch_then (qspec_then `h` assume_tac) >>
  first_x_assum drule_all >> strip_tac >>
  `observe idx h s = observe idx h t` by metis_tac[read_preserved] >>
  Cases_on `h` >> fs[]
QED

(* A client may request an ordered list of visible keys, including repeats.
   This does not expose raw bucket layout or physical insertion order. *)
Definition query_def:
  query idx s ks = MAP (\k. get_prop idx s.buckets k 0) ks
End

Theorem visible_iteration:
  !ks. EVERY keep ks /\ boot_state_rel idx see keep s t ==>
    query idx s ks = query idx t ks
Proof
  simp[query_def] >> Induct >> simp[] >> metis_tac[observable_lookup_agreement]
QED

Theorem visible_count:
  EVERY keep ks /\ boot_state_rel idx see keep s t ==>
  LENGTH (FILTER IS_SOME (query idx s ks)) = LENGTH (FILTER IS_SOME (query idx t ks))
Proof metis_tac[visible_iteration]
QED

Theorem physical_count_counterexample:
  let initial = (K [] : num -> (num # (num # datum) list) list);
      idx = (K 0 : num -> num);
      populated = put_prop idx initial 7 0 (Proc 1 1 []) in
    LENGTH (populated 0) = 1 /\ LENGTH (initial 0) = 0 /\
    (!q p. q <> 7 \/ p <> 0 ==> get_prop idx populated q p = get_prop idx initial q p)
Proof
  simp[lookup_put] >>
    simp[put_prop_def,update_sig_def] >> rw[] >> fs[]
QED

Theorem retained_occurrences:
  !xs. keep q ==>
    FILTER (\row. FST row = q) (FILTER (\row. keep (FST row)) xs) =
    FILTER (\row. FST row = q) xs
Proof
  Induct >> simp[] >> rw[] >> fs[]
QED

val _ = export_theory();
