open HolKernel Parse boolLib bossLib listTheory alistTheory validationTheory stackTheory recursiveTheory;
val _ = new_theory "direct";

(* A row consists entirely of ordered, nullary direct calls.
   Roots are parameters supplied independently of the retained rows. *)
Definition admitted_def:
  admitted full reduced drop roots <=>
    ALL_DISTINCT (MAP FST full) /\ ALL_DISTINCT (MAP FST reduced) /\ deletes full reduced drop /\
    EVERY (\f. ~MEM f drop) (MAP FST reduced) /\
    EVERY (\f. MEM f (MAP FST reduced)) roots /\
    EVERY (\r. EVERY (\f. MEM f (MAP FST reduced)) (SND r)) reduced
End

Theorem derived_seal:
  admitted full reduced drop roots ==>
  sealed full (\f. MEM f (MAP FST reduced))
Proof
  simp[admitted_def,sealed_def,EVERY_MEM] >> rw[] >>
  `~MEM f drop` by metis_tac[] >>
  `ALOOKUP full f = ALOOKUP reduced f` by metis_tac[lookup_outside_drop] >>
  `?body. MEM (f,body) reduced` by
    (fs[MEM_MAP,pairTheory.EXISTS_PROD] >> metis_tac[]) >>
  qexists_tac `body` >> simp[] >> conj_tac >-
    metis_tac[ALOOKUP_ALL_DISTINCT_MEM] >>
  first_x_assum (qspec_then `(f,body)` mp_tac) >> simp[]
QED

Theorem direct_trace:
  admitted full reduced drop (boot ++ app ++ callbacks) ==>
  !n. lookupTrace n full request (boot ++ app ++ callbacks) =
      lookupTrace n reduced request (boot ++ app ++ callbacks)
Proof
  strip_tac >> drule derived_seal >> strip_tac >>
  irule boot_then_app >>
  qexists_tac `drop` >> qexists_tac `MAP FST reduced` >>
  fs[admitted_def]
QED

Theorem drop_cycle:
  admitted [("init",["live"]);("a",["b"]);("b",["a"]);("live",["live"])]
           [("init",["live"]);("live",["live"])] ["a";"b"] ["init";"live"]
Proof
  simp[admitted_def] >> metis_tac[deletes_rules]
QED

Theorem cycle_trace:
  !n. lookupTrace n [("init",["live"]);("a",["b"]);("b",["a"]);("live",["live"])]
                    request ["init";"live"] =
      lookupTrace n [("init",["live"]);("live",["live"])] request ["init";"live"]
Proof
  mp_tac (GEN_ALL (Q.INST [`boot` |-> `["init"]`, `app` |-> `["live"]`,
                  `callbacks` |-> `[]`] (INST_TYPE [alpha |-> “:string”] direct_trace))) >>
  simp[] >> metis_tac[drop_cycle]
QED

Theorem live_edge_refused:
  !full drop. ~admitted full [("init",["live"]);("live",["live";"a"])]
                       drop ["init";"live"]
Proof
  simp[admitted_def]
QED

val _ = export_theory();
