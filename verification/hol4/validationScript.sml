open HolKernel Parse boolLib bossLib listTheory stringTheory alistTheory deletionTheory;
val _ = new_theory "validation";

(* Finite rows model the typed inputs to yc.accept?. The default is never
   looked up for a retained name. *)
Definition decode_def:
  decode rows f = case ALOOKUP rows f of NONE => Arg | SOME t => t
End

Definition checkRows_def:
  checkRows full reduced root ids <=>
    ALL_DISTINCT (MAP FST full) /\ ALL_DISTINCT (MAP FST reduced) /\
    MAP FST reduced = ids /\ closed (\f. MEM f ids) root /\
    EVERY (\r. MEM r full /\ closed (\f. MEM f ids) (SND r)) reduced
End

Theorem retained_lookup:
  checkRows full reduced root ids /\ MEM f ids ==>
  decode reduced f = decode full f /\ closed (\i. MEM i ids) (decode full f)
Proof
  simp[checkRows_def,EVERY_MEM] >> strip_tac >>
  `?t. MEM (f,t) reduced` by
    (`MEM f (MAP FST reduced)` by metis_tac[] >> pop_assum mp_tac >> simp[MEM_MAP,pairTheory.EXISTS_PROD]) >>
  first_x_assum (qspec_then `(f,t)` mp_tac) >> simp[] >> strip_tac >>
  `ALOOKUP reduced f = SOME t` by metis_tac[ALOOKUP_ALL_DISTINCT_MEM] >>
  `ALOOKUP full f = SOME t` by metis_tac[ALOOKUP_ALL_DISTINCT_MEM] >>
  simp[decode_def]
QED

Theorem checked_deletion:
  checkRows full reduced root ids ==>
    !n x. run n (decode full) x root = run n (decode reduced) x root
Proof
  strip_tac >> irule preservation >>
  qexists_tac `\i. MEM i ids` >> rw[accept_def] >>
  metis_tac[checkRows_def,retained_lookup]
QED

(* A separate, read-only language. Each primitive observes one table.
   Functions on the list include length, membership and emptiness.
   Branches may observe both tables, including in the condition. *)
Datatype:
  query = Pure num | Export (num list -> num) | Macro (num list -> num)
        | Branch query query query
End

Definition observe_def:
  (observe e m (Pure x) = x) /\
  (observe e m (Export f) = f e) /\
  (observe e m (Macro f) = f m) /\
  (observe e m (Branch c a b) =
     if observe e m c = 0 then observe e m a else observe e m b)
End

Definition mentions_def:
  (mentions (Pure x) = []) /\
  (mentions (Export f) = ["external"]) /\
  (mentions (Macro f) = ["*macros*"]) /\
  (mentions (Branch c a b) = mentions c ++ mentions a ++ mentions b)
End

Definition guard_def:
  guard names <=>
    MEM "external" names \/ MEM "shen.external-symbols" names \/ MEM "*macros*" names
End

Theorem unobserved:
  !q. ~guard (mentions q) ==> observe e m q = observe e' m' q
Proof
  Induct >> simp[guard_def,mentions_def,observe_def,MEM_APPEND] >>
  strip_tac >> fs[]
QED

(* A conservative scanner may report extra names. Even a completely
   arbitrary pair of trimmed tables is safe on the unobserved branch. *)
Theorem table_guard_sound:
  (!s. MEM s (mentions q) ==> MEM s names) ==>
  observe e m q =
    observe (if guard names then e else e')
            (if guard names then m else m') q
Proof
  strip_tac >> Cases_on `guard names` >> simp[] >>
  irule unobserved >> fs[guard_def] >> metis_tac[]
QED

Theorem unconditional_trim_unsound:
  observe [1;2] [3] (Export LENGTH) <> observe [1] [] (Export LENGTH) /\
  observe [1;2] [3] (Macro LENGTH) <> observe [1] [] (Macro LENGTH)
Proof
  EVAL_TAC
QED

(* The ordered deletion relation used by yc.subsequence. No assumption
   about the representation of a KLambda function body is needed here. *)
Inductive deletes:
  deletes [] [] [] /\
  (!r xs ys ds. deletes xs ys ds ==> deletes (r::xs) (r::ys) ds) /\
  (!f t xs ys ds. deletes xs ys ds ==> deletes ((f,t)::xs) ys (f::ds))
End

Theorem lookup_outside_drop:
  !xs ys ds. deletes xs ys ds ==>
    !f. ~MEM f ds ==> ALOOKUP xs f = ALOOKUP ys f
Proof
  ho_match_mp_tac deletes_ind >> rw[ALOOKUP_def] >>
  Cases_on `r` >> simp[ALOOKUP_def] >> metis_tac[]
QED

(* Any finite trace of lookup requests generated adaptively by the same
   client agrees if the reference never requests a deleted definition. *)
Definition lookupTrace_def:
  (lookupTrace 0 env ask state = []) /\
  (lookupTrace (SUC n) env ask state =
   case ask state of NONE => []
   | SOME (f,k) => (f,ALOOKUP env f) ::
      lookupTrace n env ask (k (ALOOKUP env f)))
End

Theorem lookup_trace_preserved:
  deletes xs ys ds ==>
  !n state. EVERY (\r. ~MEM (FST r) ds) (lookupTrace n xs ask state) ==>
  lookupTrace n xs ask state = lookupTrace n ys ask state
Proof
  strip_tac >> Induct >> simp[lookupTrace_def] >> gen_tac >>
  Cases_on `ask state` >> simp[] >> Cases_on `x` >> simp[] >>
  strip_tac >> metis_tac[lookup_outside_drop]
QED

(* Abstract completed initialization actions. Seq models strict do/let.
   A possible write in a branch is insufficient for the direct relation. *)
Datatype:
  action = Skip | Assign num | Seq action action | Choose bool action action
End

Definition direct_def:
  (direct Skip = []) /\ (direct (Assign v) = [v]) /\
  (direct (Seq a b) = direct a ++ direct b) /\
  (direct (Choose c a b) = [])
End

Definition effects_def:
  (effects Skip = []) /\ (effects (Assign v) = [v]) /\
  (effects (Seq a b) = effects a ++ effects b) /\
  (effects (Choose c a b) = if c then effects a else effects b)
End

Theorem direct_write_executed:
  !a v. MEM v (direct a) ==> MEM v (effects a)
Proof
  Induct >> simp[direct_def,effects_def,MEM_APPEND] >> metis_tac[]
QED

Theorem untaken_write:
  ~MEM v (effects (Choose F (Assign v) Skip))
Proof
  simp[effects_def]
QED

val _ = export_theory();
