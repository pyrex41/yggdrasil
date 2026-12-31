open HolKernel Parse boolLib bossLib listTheory alistTheory;
val _ = new_theory "registrations";

(* A lambda registration carries the code identity, arity and captured
   environment.  Aliases point at another registration key.  The checker
   treats the table as an ordered first-key update map, matching Shen's
   set-lambda-form-entry primitive. *)
Datatype:
  lambda_entry = Closure num num (num list) | Alias num
End

Definition update_entry_def:
  (update_entry k v [] = [(k,v)]) /\
  (update_entry k v ((h,w)::xs) =
    if k = h then (h,v)::xs else (h,w)::update_entry k v xs)
End

Definition install_entries_def:
  (install_entries table [] = table) /\
  (install_entries table ((k,v)::xs) =
    install_entries (update_entry k v table) xs)
End

Definition keep_entries_def:
  keep_entries keep xs = FILTER (\row. keep (FST row)) xs
End

Theorem filter_entry_lookup:
  !xs q. ALOOKUP (FILTER (\row. keep (FST row)) xs) q =
    if keep q then ALOOKUP xs q else NONE
Proof
  Induct >> simp[] >> Cases_on `h` >> rw[ALOOKUP_def] >> metis_tac[]
QED

Theorem update_entry_lookup:
  !xs k v q. ALOOKUP (update_entry k v xs) q =
    if q = k then SOME v else ALOOKUP xs q
Proof
  Induct >> simp[update_entry_def,ALOOKUP_def] >- metis_tac[] >>
  Cases_on `h` >> rw[update_entry_def,ALOOKUP_def] >> metis_tac[]
QED

Theorem install_entries_lookup:
  !xs table q.
    ALOOKUP (install_entries table xs) q =
      case ALOOKUP (REVERSE xs) q of
        NONE => ALOOKUP table q
      | SOME v => SOME v
Proof
  Induct >> simp[install_entries_def] >> Cases_on `h` >>
  simp[install_entries_def,REVERSE_DEF,ALOOKUP_APPEND,ALOOKUP_def,
       update_entry_lookup] >>
  rpt gen_tac >> BasicProvers.EVERY_CASE_TAC >> fs[]
QED

(* Removing registrations whose key is never observed preserves every
   retained lookup, including a later update of the same key. *)
Theorem registration_lookup_frame:
  keep q ==>
  ALOOKUP (install_entries table xs) q =
  ALOOKUP (install_entries table (keep_entries keep xs)) q
Proof
  simp[install_entries_lookup,keep_entries_def,GSYM FILTER_REVERSE,
       filter_entry_lookup] >>
  rw[] >> BasicProvers.EVERY_CASE_TAC >> fs[]
QED

(* Closure payloads are inert in this layer.  If a retained key has the same
   code, arity and captured environment, invocation produces the same call.
   This makes the representation assumption explicit for dependent proofs. *)
Definition invoke_def:
  (invoke (Closure body ar env) argc =
     if ar = argc then SOME (body,env) else NONE) /\
  (invoke (Alias _) argc = NONE)
End

Theorem closure_invocation:
  invoke (Closure body ar env) ar = SOME (body,env)
Proof simp[invoke_def]
QED

Theorem wrong_arity_refuses:
  argc <> ar ==> invoke (Closure body ar env) argc = NONE
Proof simp[invoke_def] >> metis_tac[]
QED

(* Alias resolution is a separate, explicit operation.  It refuses cycles
   and missing targets in the executable checker rather than guessing a
   closure. *)
Definition resolve_def:
  (resolve 0 table seen key = NONE) /\
  (resolve (SUC fuel) table seen key =
    if MEM key seen then NONE else
    case ALOOKUP table key of
      NONE => NONE
    | SOME (Closure body ar env) => SOME (body,ar,env)
    | SOME (Alias target) => resolve fuel table (key::seen) target)
End

Theorem resolved_closure:
  ALOOKUP table key = SOME (Closure body ar env) /\
  ~MEM key seen ==>
  resolve (SUC fuel) table seen key = SOME (body,ar,env)
Proof simp[resolve_def]
QED


Definition alias_closed_def:
  alias_closed keep table <=>
    !q target. keep q /\ ALOOKUP table q = SOME (Alias target) ==> keep target
End

Theorem resolve_frame:
  alias_closed keep a /\ (!q. keep q ==> ALOOKUP a q = ALOOKUP b q) ==>
  !fuel seen key. keep key ==> resolve fuel a seen key = resolve fuel b seen key
Proof
  strip_tac >> Induct >> simp[resolve_def] >> rpt strip_tac >>
  `ALOOKUP b key = ALOOKUP a key` by metis_tac[] >>
  pop_assum (fn th => PURE_REWRITE_TAC[th]) >>
  BasicProvers.EVERY_CASE_TAC >> fs[alias_closed_def] >> metis_tac[]
QED

Theorem filtered_resolve:
  alias_closed keep (install_entries table xs) /\ keep key ==>
  resolve fuel (install_entries table xs) seen key =
  resolve fuel (install_entries table (keep_entries keep xs)) seen key
Proof metis_tac[resolve_frame,registration_lookup_frame]
QED

val _ = export_theory();
