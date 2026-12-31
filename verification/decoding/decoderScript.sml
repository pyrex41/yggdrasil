open HolKernel Parse boolLib bossLib listTheory bytesTheory;
val _ = new_theory "decoder";

Definition files_def:
  (files [] programs <=> programs = []) /\
  (files (b::bs) programs <=>
    ?xs rest. programs = xs::rest /\ decoded [Mark 10;Mark 10] b xs /\ files bs rest)
End

Theorem ordered_unique:
  !bs ps qs. files bs ps /\ files bs qs ==> ps = qs
Proof
  Induct >> simp[files_def] >> rpt strip_tac >> metis_tac[decoded_unique]
QED

Theorem ordered_roundtrip:
  !bs ps. files bs ps ==>
    MAP (\xs. render (print_forms [Mark 10;Mark 10] xs)) ps = bs
Proof
  Induct >> simp[files_def] >> rpt strip_tac >> fs[] >> metis_tac[decoded_roundtrip]
QED

Definition form_bytes_def:
  form_bytes x = render (flatten x)
End

Theorem render_append:
  !xs ys. render (xs ++ ys) = render xs ++ render ys
Proof Induct >> simp[render_def]
QED

Theorem forms_append:
  !a b sep. print_forms sep (a ++ b) = print_forms sep a ++ print_forms sep b
Proof Induct >> simp[print_forms_def]
QED

Theorem drop_pre:
  !a b :num list. DROP (LENGTH a) (a ++ b) = b
Proof Induct >> simp[]
QED

Theorem take_pre:
  !a b :num list. TAKE (LENGTH a) (a ++ b) = a
Proof Induct >> simp[]
QED

Theorem middle_slice:
  !pre x post : num list. TAKE (LENGTH x) (DROP (LENGTH pre) (pre ++ (x ++ post))) = x
Proof
  metis_tac[drop_pre,take_pre]
QED

Theorem source_span:
  !pre x post b.
  decoded [Mark 10;Mark 10] b (pre ++ x::post) ==>
  TAKE (LENGTH (form_bytes x))
    (DROP (LENGTH (render (print_forms [Mark 10;Mark 10] pre))) b) = form_bytes x
Proof
  rpt strip_tac >> drule decoded_roundtrip >> strip_tac >>
  first_x_assum (fn th => PURE_REWRITE_TAC[GSYM th]) >>
  PURE_REWRITE_TAC[forms_append,print_forms_def,form_bytes_def,render_append,GSYM APPEND_ASSOC,middle_slice] >> REFL_TAC
QED

Definition formal_tail_def:
  (formal_tail Close = SOME []) /\
  (formal_tail (More (Atom (Word w)) rest) = OPTION_MAP (CONS w) (formal_tail rest)) /\
  (formal_tail _ = NONE)
End

Definition formals_def:
  (formals Empty = SOME []) /\
  (formals (Group (Atom (Word w)) rest) = OPTION_MAP (CONS w) (formal_tail rest)) /\
  (formals _ = NONE)
End

Definition definition_row_def:
  (definition_row (Group (Atom (Word tag))
    (More (Atom (Word name)) (More args (More body Close)))) =
     if tag = [100;101;102;117;110] then
      case formals args of NONE => NONE | SOME xs =>
        if ALL_DISTINCT xs then SOME (name,xs,body) else NONE
     else NONE) /\
  (definition_row _ = NONE)
End

Definition kernel_rows_def:
  kernel_rows b rows <=>
    ALL_DISTINCT (MAP FST rows) /\
    ?xs. decoded [Mark 10;Mark 10] b xs /\ MAP definition_row xs = MAP SOME rows
End

Theorem map_some:
  !xs ys. MAP SOME xs = MAP SOME ys ==> xs = ys
Proof Induct >> rpt gen_tac >> Cases_on `ys` >> simp[]
QED

Theorem kernel_rows_unique:
  kernel_rows b xs /\ kernel_rows b ys ==> xs = ys
Proof
  rw[kernel_rows_def] >>
  `MAP SOME xs = MAP SOME ys` by metis_tac[decoded_unique] >>
  metis_tac[map_some]
QED
val _ = export_theory();
