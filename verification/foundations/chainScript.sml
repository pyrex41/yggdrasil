open HolKernel Parse boolLib bossLib listTheory alistTheory
     validationTheory stackTheory directTheory bytesTheory;
val _ = new_theory "chain";

(* The direct machine uses byte strings as opaque names. Keyword values
   below are the ASCII codes of shen.initialise, true, do and defun. *)
Definition entry_def:
  entry = [115;104;101;110;46;105;110;105;116;105;97;108;105;115;101:num]
End

Definition call_tree_def:
  call_tree f = Group (Atom (Word f)) Close
End

Definition body_tree_def:
  (body_tree [] = Atom (Word [116;114;117;101])) /\
  (body_tree (f::fs) =
     Group (Atom (Word [100;111])) (More (call_tree f) (More (body_tree fs) Close)))
End

Definition row_tree_def:
  row_tree (f,fs) =
    Group (Atom (Word [100;101;102;117;110]))
          (More (Atom (Word f)) (More Empty (More (body_tree fs) Close)))
End

Theorem body_injective:
  !xs ys. body_tree xs = body_tree ys <=> xs = ys
Proof
  Induct >> Cases_on `ys` >> simp[body_tree_def,call_tree_def]
QED

Theorem rows_injective:
  !xs ys. MAP row_tree xs = MAP row_tree ys <=> xs = ys
Proof
  Induct >> Cases_on `ys` >> simp[] >>
  Cases_on `h` >> Cases_on `h'` >> simp[row_tree_def,body_injective]
QED

Theorem calls_injective:
  !xs ys. MAP call_tree xs = MAP call_tree ys <=> xs = ys
Proof
  Induct >> Cases_on `ys` >> simp[call_tree_def]
QED

Definition inventory_def:
  inventory kernel app rows calls <=>
    decoded [Mark 10;Mark 10] kernel (MAP row_tree rows) /\
    decoded [Mark 10;Mark 10] app (MAP call_tree calls)
End

Theorem inventory_unique:
  inventory kernel app rows calls /\ inventory kernel app rows' calls' ==>
  rows = rows' /\ calls = calls'
Proof
  simp[inventory_def] >> metis_tac[decoded_unique,rows_injective,calls_injective]
QED

(* NONE means the prefix ran out of steps. A missing binding is an error. *)
Definition execute_def:
  (execute 0 env pending = NONE) /\
  (execute (SUC n) env [] = SOME T) /\
  (execute (SUC n) env (f::rest) =
    case ALOOKUP env f of
      NONE => SOME F
    | SOME body => execute n env (body ++ rest))
End

Theorem execute_preserved:
  deletes full reduced drop /\ sealed full keep /\
  (!f. keep f ==> ~MEM f drop) ==>
  !n pending. EVERY keep pending ==>
    execute n full pending = execute n reduced pending
Proof
  strip_tac >> Induct >> simp[execute_def] >> Cases >> simp[execute_def] >>
  strip_tac >>
  `?body. ALOOKUP full h = SOME body /\ EVERY keep body` by metis_tac[sealed_def] >>
  `ALOOKUP reduced h = SOME body` by metis_tac[lookup_outside_drop] >>
  simp[]
QED

Definition accepts_def:
  accepts b r a <=>
    ?full reduced calls drop.
      inventory b a full calls /\ inventory r a reduced calls /\
      admitted full reduced drop (entry::calls)
End

Theorem prefix_preservation:
  !full reduced calls drop.
    admitted full reduced drop (entry::calls) ==>
    !n. execute n full (entry::calls) = execute n reduced (entry::calls)
Proof
  rpt gen_tac >> strip_tac >> drule derived_seal >> strip_tac >>
  fs[admitted_def] >> gen_tac >>
  irule (SPEC_ALL execute_preserved |> GEN_ALL) >>
  qexists_tac `drop` >> qexists_tac `\f. MEM f (MAP FST reduced)` >>
  fs[EVERY_MEM]
QED

Definition observes_def:
  observes b a obs <=>
    ?rows calls. inventory b a rows calls /\
      case obs of
        NONE => (!n. execute n rows (entry::calls) = NONE)
      | SOME result => (?n. execute n rows (entry::calls) = SOME result)
End

Theorem fixed_observation:
  inventory b a rows calls ==>
  (observes b a obs <=>
    case obs of
      NONE => (!n. execute n rows (entry::calls) = NONE)
    | SOME result => (?n. execute n rows (entry::calls) = SOME result))
Proof
  simp[observes_def] >> metis_tac[inventory_unique]
QED

Theorem byte_preservation:
  accepts b r a ==> !obs. observes b a obs <=> observes r a obs
Proof
  simp[accepts_def] >> rpt strip_tac >>
  imp_res_tac prefix_preservation >>
  imp_res_tac fixed_observation >> fs[]
QED

Definition ascii_def:
  ascii (s:string) = MAP ORD s
End

Definition full_example_def:
  full_example = ascii
    "(defun shen.initialise () (do (yg.start) true))\n\n(defun yg.a () (do (yg.b) true))\n\n(defun yg.b () (do (yg.a) true))\n\n(defun yg.start () true)\n\n(defun yg.live () (do (yg.live) true))\n\n"
End

Definition reduced_example_def:
  reduced_example = ascii
    "(defun shen.initialise () (do (yg.start) true))\n\n(defun yg.start () true)\n\n(defun yg.live () (do (yg.live) true))\n\n"
End

Definition app_example_def:
  app_example = ascii "(yg.live)\n\n"
End

Definition small_rows_def:
  small_rows = [(entry,[ascii "yg.start"]); (ascii "yg.start",[]);
                (ascii "yg.live",[ascii "yg.live"])]
End

Definition big_rows_def:
  big_rows = [(entry,[ascii "yg.start"]); (ascii "yg.a",[ascii "yg.b"]);
              (ascii "yg.b",[ascii "yg.a"]); (ascii "yg.start",[]);
              (ascii "yg.live",[ascii "yg.live"])]
End

Theorem literal_bytes:
  full_example = render (print_forms [Mark 10;Mark 10] (MAP row_tree big_rows)) /\
  reduced_example = render (print_forms [Mark 10;Mark 10] (MAP row_tree small_rows)) /\
  app_example = render (print_forms [Mark 10;Mark 10] (MAP call_tree [ascii "yg.live"]))
Proof
  EVAL_TAC
QED

Definition shaped_def:
  (shaped m (Atom t) <=> m = Term /\ (case t of Mark _ => F | _ => T)) /\
  (shaped m Empty <=> m = Term) /\
  (shaped m Close <=> m = Tail) /\
  (shaped m (Group x xs) <=> m = Term /\ shaped Term x /\ shaped Tail xs) /\
  (shaped m (More x xs) <=> m = Tail /\ shaped Term x /\ shaped Tail xs)
End

Theorem shaped_reads:
  !x m rest. shaped m x ==> reads m (flatten x ++ rest) x rest
Proof
  Induct >> simp[shaped_def,flatten_def] >> rw[] >-
    (Cases_on `t` >> fs[] >> metis_tac[reads_rules]) >>
  metis_tac[reads_rules,APPEND_ASSOC]
QED

Definition top_def:
  top x <=> shaped Term x /\ HD (flatten x) = Mark 40 /\ flatten x <> []
End

Theorem top_document:
  !xs. EVERY top xs ==> document sep (print_forms sep xs) xs
Proof
  Induct >> simp[document_def,print_forms_def,top_def] >> gen_tac >> strip_tac >>
  conj_tac >- (Cases_on `flatten h` >> fs[]) >>
  metis_tac[shaped_reads,APPEND_ASSOC]
QED

Theorem readback:
  EVERY top xs /\ xs <> [] /\ EVERY (\x. height x <= 512) xs /\
  canonical (print_forms [Mark 10;Mark 10] xs) /\
  LENGTH (render (print_forms [Mark 10;Mark 10] xs)) <= 400000 ==>
  decoded [Mark 10;Mark 10] (render (print_forms [Mark 10;Mark 10] xs)) xs
Proof
  strip_tac >> irule canonical_readback >> simp[top_document]
QED

Theorem concrete_inventory:
  inventory full_example app_example big_rows [ascii "yg.live"] /\
  inventory reduced_example app_example small_rows [ascii "yg.live"]
Proof
  rewrite_tac[inventory_def,literal_bytes] >> rpt conj_tac >>
  irule readback >> EVAL_TAC
QED

Theorem concrete_accept:
  accepts full_example reduced_example app_example
Proof
  rw[accepts_def] >>
  qexists_tac `big_rows` >> qexists_tac `small_rows` >>
  qexists_tac `[ascii "yg.live"]` >>
  qexists_tac `[ascii "yg.a";ascii "yg.b"]` >>
  simp[concrete_inventory,admitted_def] >>
  rpt conj_tac >> TRY (EVAL_TAC >> NO_TAC) >>
  rewrite_tac[big_rows_def,small_rows_def] >> metis_tac[deletes_rules]
QED

Theorem live_diverges:
  !n. execute n small_rows [ascii "yg.live"] = NONE
Proof
  Induct >> simp[execute_def] >>
  `ALOOKUP small_rows (ascii "yg.live") = SOME [ascii "yg.live"]` by EVAL_TAC >>
  simp[]
QED

Theorem concrete_diverges:
  observes full_example app_example NONE /\ observes reduced_example app_example NONE
Proof
  rewrite_tac[MATCH_MP byte_preservation concrete_accept] >>
  simp[MATCH_MP fixed_observation (CONJUNCT2 concrete_inventory)] >>
  `ALOOKUP small_rows entry = SOME [ascii "yg.start"]` by EVAL_TAC >>
  `ALOOKUP small_rows (ascii "yg.start") = SOME []` by EVAL_TAC >>
  Cases >> simp[execute_def] >> Cases_on `n'` >> simp[execute_def,live_diverges]
QED

Theorem concrete_returns:
  observes full_example (ascii "(yg.start)\n\n") (SOME T) /\
  observes reduced_example (ascii "(yg.start)\n\n") (SOME T)
Proof
  `decoded [Mark 10;Mark 10] (ascii "(yg.start)\n\n") (MAP call_tree [ascii "yg.start"])`
    by (`ascii "(yg.start)\n\n" =
           render (print_forms [Mark 10;Mark 10] (MAP call_tree [ascii "yg.start"]))`
        by EVAL_TAC >> pop_assum (fn th => rewrite_tac[th]) >>
        irule readback >> EVAL_TAC) >>
  mp_tac concrete_inventory >> simp[inventory_def] >> strip_tac >>
  simp[observes_def,inventory_def] >> conj_tac >-
    (qexists_tac `big_rows` >> qexists_tac `[ascii "yg.start"]` >>
     simp[] >> qexists_tac `4` >> EVAL_TAC) >>
  qexists_tac `small_rows` >> qexists_tac `[ascii "yg.start"]` >>
  simp[] >> qexists_tac `4` >> EVAL_TAC
QED

(* Functional model of yd.align. Both cursors must finish together with
   the witness. Compare the complete body before advancing the right side. *)
Definition align_def:
  (align [] rs ds ks <=> rs = [] /\ ds = []) /\
  (align ((f,body)::fs) rs ds ks <=>
    if rs <> [] /\ HD rs = (f,body)
    then EVERY (\g. MEM g ks) body /\ align fs (TL rs) ds ks
    else ds <> [] /\ HD ds = f /\ ~MEM f ks /\ align fs rs (TL ds) ks)
End

Theorem align_sound:
  !fs rs ds ks. align fs rs ds ks ==>
    deletes fs rs ds /\ EVERY (\f. ~MEM f ks) ds /\
    EVERY (\r. EVERY (\g. MEM g ks) (SND r)) rs
Proof
  Induct >- (rw[align_def] >> metis_tac[deletes_rules]) >>
  Cases_on `h` >> rpt gen_tac >> simp[align_def] >>
  Cases_on `rs` >> Cases_on `ds` >> simp[] >>
  rw[] >> first_x_assum drule >> simp[] >> metis_tac[deletes_rules]
QED

Definition check_rows_def:
  check_rows fs rs ds calls <=>
    ALL_DISTINCT (MAP FST fs) /\ ALL_DISTINCT (MAP FST rs) /\
    EVERY (\f. MEM f (MAP FST rs)) (entry::calls) /\
    align fs rs ds (MAP FST rs)
End

Theorem checked_admission:
  check_rows fs rs ds calls ==> admitted fs rs ds (entry::calls)
Proof
  simp[check_rows_def,admitted_def] >> strip_tac >>
  drule align_sound >> simp[EVERY_MEM] >> metis_tac[]
QED

Theorem checked_observations:
  inventory b a fs calls /\ inventory r a rs calls /\ check_rows fs rs ds calls ==>
  !obs. observes b a obs <=> observes r a obs
Proof
  strip_tac >> irule byte_preservation >>
  metis_tac[accepts_def,checked_admission]
QED

Theorem concrete_checked:
  check_rows big_rows small_rows [ascii "yg.a";ascii "yg.b"] [ascii "yg.live"] /\
  ~check_rows big_rows small_rows [ascii "yg.b";ascii "yg.a"] [ascii "yg.live"] /\
  ~check_rows big_rows small_rows [ascii "yg.a";ascii "yg.b"] [ascii "yg.a"]
Proof
  EVAL_TAC
QED

(* Immutable private directory model. The stage is an association list
   in arbitrary physical order. The consumer traverses the requested order.
   Readers of an incomplete directory get NONE. *)
Definition collect_def:
  (collect store [] = SOME []) /\
  (collect store (name::names) =
    case ALOOKUP store name of
      NONE => NONE
    | SOME data => OPTION_MAP (CONS (name,data)) (collect store names))
End

Theorem collect_same:
  !files store. ALL_DISTINCT (MAP FST store) /\
      (!item. MEM item files ==> MEM item store) ==>
    collect store (MAP FST files) = SOME files
Proof
  Induct >> simp[collect_def] >> Cases_on `h` >> simp[collect_def] >>
  rpt strip_tac >>
  `ALOOKUP store q = SOME r` by metis_tac[ALOOKUP_ALL_DISTINCT_MEM] >>
  `collect store (MAP FST files) = SOME files` by metis_tac[] >> simp[]
QED

Definition release_stage_def:
  release_stage check files store =
    if ALL_DISTINCT (MAP FST store) /\ ALL_DISTINCT (MAP FST files) /\
       LENGTH store = LENGTH files /\ check files /\
       collect store (MAP FST files) = SOME files
    then SOME (MAP FST files,store)
    else NONE
End

Theorem handoff_exact:
  release_stage check files store = SOME (names,private) ==>
    !reader. OPTION_MAP reader (collect private names) = SOME (reader files) /\ check files
Proof
  rw[release_stage_def] >> fs[]
QED

Theorem stage_available:
  ALL_DISTINCT (MAP FST files) /\ check files ==>
    release_stage check files files = SOME (MAP FST files,files)
Proof
  simp[release_stage_def,collect_same]
QED

val _ = export_theory();
