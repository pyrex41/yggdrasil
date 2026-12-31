open HolKernel Parse boolLib bossLib listTheory alistTheory signaturesTheory;
val _ = new_theory "metadata";

(* Typed model of hashkey's map (lambda X (string->n X)) (explode K).
   Empty characters and arbitrary callback replacement explicitly refuse. *)
Datatype:
  callback = ByteOf | Unknown
End

Definition apply_cb_def:
  (apply_cb ByteOf (b::bs) = SOME b) /\
  (apply_cb _ _ = NONE)
End

Definition map_loop_def:
  (map_loop cb [] acc = SOME (REVERSE acc)) /\
  (map_loop cb (c::cs) acc =
    case apply_cb cb c of NONE => NONE | SOME b => map_loop cb cs (b::acc))
End

Theorem map_bytes:
  !bs acc. map_loop ByteOf (MAP (\b. [b]) bs) acc = SOME (REVERSE acc ++ bs)
Proof
  Induct >> simp[map_loop_def,apply_cb_def,REVERSE_DEF]
QED

Definition prod_def:
  (prod [] a = a) /\
  (prod (b::bs) a =
     prod bs (if b = 0 then a else if 10000000000 < a then a + b else a * b))
End

Definition hash_input_def:
  hash_input cb bs =
    OPTION_MAP (\ns. prod ns 1) (map_loop cb (MAP (\b. [b]) bs) [])
End

Theorem hash_conversion:
  (!bs. hash_input ByteOf bs = SOME (prod bs 1)) /\
  (!b bs. hash_input Unknown (b::bs) = NONE)
Proof
  simp[hash_input_def,map_bytes,map_loop_def,apply_cb_def]
QED

(* shen.assoc-set has the same recursive, first-key update as assoc-> on
   proper pair lists. Keys may share a bucket. *)
Theorem assoc_update:
  !xs k v q. ALOOKUP (update_sig k v xs) q =
    if q = k then SOME v else ALOOKUP xs q
Proof
  Induct >> simp[update_sig_def,ALOOKUP_def] >- metis_tac[] >>
  Cases_on `h` >> rw[update_sig_def,ALOOKUP_def] >> metis_tac[]
QED

Definition attrs_def:
  attrs index buckets key =
    case ALOOKUP (buckets (index key)) key of NONE => [] | SOME props => props
End

Definition get_prop_def:
  get_prop index buckets key property = ALOOKUP (attrs index buckets key) property
End

Definition put_prop_def:
  put_prop index buckets key property v =
    let updated = update_sig property v (attrs index buckets key) in
      \slot. if slot = index key
             then update_sig key updated (buckets slot) else buckets slot
End

Theorem lookup_put:
  get_prop idx (put_prop idx store k p v) q r =
  if q = k /\ r = p then SOME v else get_prop idx store q r
Proof
  Cases_on `q = k` >> Cases_on `idx q = idx k` >>
  simp[get_prop_def,put_prop_def,attrs_def,assoc_update] >> fs[]
QED

Definition register_def:
  (register idx prop store [] = store) /\
  (register idx prop store ((k,v)::xs) =
    register idx prop (put_prop idx store k prop v) xs)
End

Theorem register_lookup:
  !xs store q r.
    get_prop idx (register idx prop store xs) q r =
      case ALOOKUP (REVERSE xs) q of
        NONE => get_prop idx store q r
      | SOME v => if r = prop then SOME v else get_prop idx store q r
Proof
  Induct >> simp[register_def] >> Cases_on `h` >>
  simp[register_def,REVERSE_DEF,ALOOKUP_APPEND,ALOOKUP_def,lookup_put] >>
  rpt gen_tac >> BasicProvers.EVERY_CASE_TAC >> fs[]
QED

Theorem filter_lookup:
  !xs q. ALOOKUP (FILTER (\row. keep (FST row)) xs) q =
    if keep q then ALOOKUP xs q else NONE
Proof
  Induct >> simp[] >> Cases_on `h` >> rw[ALOOKUP_def] >> metis_tac[]
QED

Theorem registration_frame:
  keep q \/ r <> prop ==>
  get_prop idx (register idx prop store xs) q r =
    get_prop idx (register idx prop store (FILTER (\row. keep (FST row)) xs)) q r
Proof
  simp[register_lookup,GSYM FILTER_REVERSE,filter_lookup] >>
  rw[] >> BasicProvers.EVERY_CASE_TAC >> fs[]
QED

Theorem deleted_observer:
  ~keep q /\ ALOOKUP (REVERSE xs) q = SOME v /\
  get_prop idx store q prop = NONE ==>
  get_prop idx (register idx prop store xs) q prop = SOME v /\
  get_prop idx (register idx prop store (FILTER (\row. keep (FST row)) xs)) q prop = NONE
Proof
  simp[register_lookup,GSYM FILTER_REVERSE,filter_lookup]
QED

val _ = export_theory();
