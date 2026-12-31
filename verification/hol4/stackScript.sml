open HolKernel Parse boolLib bossLib listTheory alistTheory validationTheory;
val _ = new_theory "stack";

(* A direct-call control machine. A row is a sequence of calls.
   Pending boot and application calls share a stack. Recursion may diverge.
   An absent row stops execution. *)
Definition request_def:
  (request [] = NONE) /\
  (request (f::rest) =
    SOME (f,\answer. case answer of NONE => [] | SOME body => body ++ rest))
End

Definition sealed_def:
  sealed env keep <=>
    !f. keep f ==> ?body. ALOOKUP env f = SOME body /\ EVERY keep body
End

Theorem stack_safe:
  sealed env keep ==>
  !n pending. EVERY keep pending ==>
    EVERY (\r. keep (FST r)) (lookupTrace n env request pending)
Proof
  simp[sealed_def] >> strip_tac >> Induct >> simp[lookupTrace_def] >>
  Cases >> simp[request_def] >> strip_tac >>
  `?body. ALOOKUP env h = SOME body /\ EVERY keep body` by metis_tac[] >> simp[] >>
  metis_tac[EVERY_APPEND]
QED

(* The list ks presents a finite set. Duplicates have no effect. *)
Theorem boot_then_app:
  deletes full reduced drop /\ sealed full (\f. MEM f ks) /\
  EVERY (\f. ~MEM f drop) ks /\
  EVERY (\f. MEM f ks) boot /\ EVERY (\f. MEM f ks) app ==>
  !n. lookupTrace n full request (boot ++ app) =
      lookupTrace n reduced request (boot ++ app)
Proof
  strip_tac >> gen_tac >>
  irule lookup_trace_preserved >> qexists_tac `drop` >> simp[] >>
  drule stack_safe >>
  disch_then (qspecl_then [`n`, `boot ++ app`] mp_tac) >>
  simp[] >> fs[EVERY_MEM] >> metis_tac[]
QED

Theorem recursive_example:
  !n. lookupTrace n [("init",[]);("loop",["loop"]);("dead",[])]
          request (["init"] ++ ["loop"]) =
      lookupTrace n [("init",[]);("loop",["loop"])]
          request (["init"] ++ ["loop"])
Proof
  strip_tac >> irule (SPEC_ALL boot_then_app |> GEN_ALL) >>
  qexists_tac `["dead"]` >> qexists_tac `["init";"loop"]` >>
  simp[sealed_def,ALOOKUP_def] >> rw[] >>
  simp[ALOOKUP_def] >> metis_tac[deletes_rules]
QED

val _ = export_theory();
