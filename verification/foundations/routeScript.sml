open HolKernel Parse boolLib bossLib listTheory stringTheory
     bytesTheory chainTheory printerTheory applicationTheory;
val _ = new_theory "route";

Datatype:
  guard = IsFail | IsList | IsText | IsVector | Always
End

Datatype:
  branch = Ellipsis | ListPrint | TextPrint | VectorPrint | AtomPrint | Marker
End

Definition guards_def:
  guards vectorCase = [(IsFail,Ellipsis); (IsList,ListPrint); (IsText,TextPrint);
                       (IsVector,vectorCase); (Always,AtomPrint)]
End

Definition predicate_def:
  (predicate IsFail = binary "=" (word "V7118") (Group (word "fail") Close)) /\
  (predicate IsList = unary "shen.list?" (word "V7118")) /\
  (predicate IsText = unary "string?" (word "V7118")) /\
  (predicate IsVector = unary "absvector?" (word "V7118")) /\
  (predicate Always = word "true")
End

Definition branch_tree_def:
  (branch_tree Ellipsis = quoted "...") /\
  (branch_tree ListPrint = binary "shen.list->str" (word "V7118") (word "V7119")) /\
  (branch_tree TextPrint = binary "shen.str->str" (word "V7118") (word "V7119")) /\
  (branch_tree VectorPrint = binary "shen.vector->str" (word "V7118") (word "V7119")) /\
  (branch_tree AtomPrint = unary "shen.atom->str" (word "V7118")) /\
  (branch_tree Marker = quoted "VECTOR-HIT")
End

Definition rules_tree_def:
  (rules_tree [] = Close) /\
  (rules_tree ((g,b)::rs) =
    More (Group (predicate g) (More (branch_tree b) Close)) (rules_tree rs))
End

Definition printer_row_def:
  printer_row rules =
    Group (word "defun") (More (word "shen.arg->str")
      (More (Group (word "V7118") (More (word "V7119") Close))
        (More (Group (word "cond") (rules_tree rules)) Close)))
End

Definition original_file_def:
  original_file = ascii "(defun shen.arg->str (V7118 V7119) (cond ((= V7118 (fail)) \"...\") ((shen.list? V7118) (shen.list->str V7118 V7119)) ((string? V7118) (shen.str->str V7118 V7119)) ((absvector? V7118) (shen.vector->str V7118 V7119)) (true (shen.atom->str V7118))))\n\n"
End
Definition marked_file_def:
  marked_file = ascii "(defun shen.arg->str (V7118 V7119) (cond ((= V7118 (fail)) \"...\") ((shen.list? V7118) (shen.list->str V7118 V7119)) ((string? V7118) (shen.str->str V7118 V7119)) ((absvector? V7118) \"VECTOR-HIT\") (true (shen.atom->str V7118))))\n\n"
End

Theorem route_bytes:
  decoded [Mark 10;Mark 10] original_file [printer_row (guards VectorPrint)] /\
  decoded [Mark 10;Mark 10] marked_file [printer_row (guards Marker)]
Proof
  `original_file = render (print_forms [Mark 10;Mark 10] [printer_row (guards VectorPrint)])`
    by EVAL_TAC >>
  `marked_file = render (print_forms [Mark 10;Mark 10] [printer_row (guards Marker)])`
    by EVAL_TAC >>
  ASM_REWRITE_TAC[] >> conj_tac >> irule readback >> EVAL_TAC
QED

(* The modeled application values have no string constructor. *)
Definition holds_def:
  (holds IsFail v <=> v = Symbol "shen.fail!") /\
  (holds IsList v <=> v = Nil \/ ?h t. v = Cell h t) /\
  (holds IsText v <=> F) /\
  (holds IsVector v <=> ?a. v = Vector a) /\
  (holds Always v <=> T)
End

Definition choose_def:
  (choose [] v = NONE) /\
  (choose ((g,b)::rs) v = if holds g v then SOME b else choose rs v)
End

Theorem guard_congruence:
  (!a. v <> Vector a) ==>
    choose (guards x) v = choose (guards y) v
Proof
  simp[guards_def,choose_def,holds_def] >> metis_tac[]
QED

Theorem print_dispatch:
  print_slice app fuel root /\ visited root v ==>
  !x y. choose (guards x) v = choose (guards y) v
Proof
  metis_tac[bounded_print_safe,guard_congruence]
QED

(* List printer dispatch arguments in evaluation order. A nested list
   starts with its own limit. A dotted tail is itself a printer input. *)
Definition inputs_def:
  (inputs lim n tail Nil = if tail then [] else [Nil]) /\
  (inputs lim n tail (Cell h t) =
    (if tail then [] else [Cell h t]) ++
    (if n = 0 then [] else inputs lim lim F h ++ inputs lim (n-1) T t)) /\
  (inputs lim n tail v = if tail /\ n = 0 then [] else [v])
End

Theorem inputs_visited:
  !v lim n tail x. MEM x (inputs lim n tail v) ==> visited v x
Proof
  Induct >> rw[inputs_def] >> fs[] >> metis_tac[visited_rules]
QED

Definition dispatch_trace_def:
  dispatch_trace rules lim root = MAP (choose rules) (inputs lim lim F root)
End

Theorem trace_invariance:
  print_slice app fuel root ==>
    !lim x y. dispatch_trace (guards x) lim root = dispatch_trace (guards y) lim root
Proof
  rw[dispatch_trace_def] >> irule MAP_CONG >> simp[] >>
  metis_tac[inputs_visited,print_dispatch]
QED

Theorem vector_detected:
  dispatch_trace (guards VectorPrint) 20 (Cell (Vector 0) Nil) =
    [SOME ListPrint; SOME VectorPrint] /\
  dispatch_trace (guards Marker) 20 (Cell (Vector 0) Nil) =
    [SOME ListPrint; SOME Marker]
Proof
  simp[dispatch_trace_def,inputs_def,guards_def,choose_def,holds_def]
QED

(* A failing str may invoke shen.funexstring, which reenters with
   gensym (intern "x"). Account for any returned symbol. *)
Inductive printer_entry:
  (!app fuel root v. print_slice app fuel root /\ visited root v ==> printer_entry v) /\
  (!s. printer_entry (Symbol s))
End

Theorem printer_entry_plain:
  !v. printer_entry v ==> !a. v <> Vector a
Proof
  ho_match_mp_tac printer_entry_ind >> simp[] >> metis_tac[bounded_print_safe]
QED

Theorem route_identified:
  decoded [Mark 10;Mark 10] original_file [printer_row (guards x)] /\
  decoded [Mark 10;Mark 10] marked_file [printer_row (guards y)] ==>
  x = VectorPrint /\ y = Marker
Proof
  strip_tac >>
  `[printer_row (guards x)] = [printer_row (guards VectorPrint)] /\
   [printer_row (guards y)] = [printer_row (guards Marker)]`
    by metis_tac[route_bytes,decoded_unique] >>
  pop_assum mp_tac >> pop_assum mp_tac >> simp[printer_row_def,guards_def,rules_tree_def] >>
  Cases_on `x` >> Cases_on `y` >> EVAL_TAC
QED

Theorem guarded_calls:
  decoded [Mark 10;Mark 10] original_file [printer_row (guards x)] /\
  decoded [Mark 10;Mark 10] marked_file [printer_row (guards y)] /\
  printer_entry v ==>
  choose (guards x) v = choose (guards y) v /\
  choose (guards x) v <> SOME VectorPrint
Proof
  strip_tac >> drule printer_entry_plain >> strip_tac >>
  `x = VectorPrint` by metis_tac[route_identified] >>
  conj_tac >- metis_tac[guard_congruence] >>
  rw[guards_def,choose_def,holds_def] >> fs[]
QED

val _ = export_theory();
