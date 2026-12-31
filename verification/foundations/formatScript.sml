open HolKernel Parse boolLib bossLib listTheory stringTheory ASCIInumbersTheory
     chainTheory printerTheory applicationTheory routeTheory outputTheory;
val _ = new_theory "format";

(* Successful shen.a formatting, a fixed maxseq, and a parameter for
   arbitrary vector text. The full dispatch may have other effects. *)
Definition brackets_def:
  brackets tail text = if tail then text else "[" ++ text ++ "]"
End

Definition dotted_def:
  dotted tail n text =
    if tail then (if n = 0 then "... etc" else "| " ++ text) else text
End

Definition show_value_def:
  (show_value vec lim n tail Nil = brackets tail "") /\
  (show_value vec lim n tail (Number k) = dotted tail n (num_to_dec_string k)) /\
  (show_value vec lim n tail (Symbol s) =
     dotted tail n (if s = "shen.fail!" then "..." else s)) /\
  (show_value vec lim n tail (Vector a) = dotted tail n (vec a)) /\
  (show_value vec lim n tail (Cell x xs) =
    brackets tail
      (if n = 0 then "... etc"
       else show_value vec lim lim F x ++
           (if xs = Nil then "" else " " ++ show_value vec lim (n-1) T xs)))
End

Theorem show_independent:
  !v. plain_data v ==> !vec vec' lim n tail.
    show_value vec lim n tail v = show_value vec' lim n tail v
Proof
  Induct >> simp[plain_data_def,show_value_def] >>
  rpt strip_tac >> metis_tac[]
QED

Theorem slice_plain:
  !v. (!a. ~visited v (Vector a)) ==> plain_data v
Proof
  Induct >> simp[plain_data_def] >> metis_tac[visited_rules]
QED

Definition output_of_def:
  output_of vec lim prefix v hush strategy history =
    print_bytes hush strategy history
      (ascii (prefix ++ show_value vec lim lim F v ++ "\n"))
End

Theorem adaptive_preservation:
  print_slice app fuel v ==>
  !vec vec' lim prefix hush strategy history.
    output_of vec lim prefix v hush strategy history =
    output_of vec' lim prefix v hush strategy history
Proof
  simp[output_of_def] >> metis_tac[bounded_print_safe,slice_plain,show_independent]
QED

val _ = computeLib.add_funs [numposrepTheory.n2l_def,HEX_def];

Theorem printed_lines:
  show_value vec 20 20 F (Number 6765) = "6765" /\
  show_value vec 20 20 F
    (Cell (Symbol "blue") (Cell (Symbol "green") (Cell (Symbol "blue") Nil))) =
    "[blue green blue]"
Proof
  rewrite_tac[show_value_def,dotted_def,num_to_dec_string_def,n2s_def] >> EVAL_TAC
QED

Definition fixture_run_def:
  fixture_run app vec strategy history =
    if app = fib_file then
      OPTION_MAP (\v. output_of vec 20 "fib 20 = " v F strategy history)
        (printed 21 fib_body Twenty)
    else if app = symbolic_file then
      OPTION_MAP (\v. output_of vec 20 "" v F strategy history)
        (printed 4 sub_body sub_input)
    else NONE
End

Theorem fixture_protocols:
  !vec strategy history.
    fixture_run fib_file vec strategy history =
      SOME (send strategy history (ascii "fib 20 = 6765\n") (ascii "fib 20 = 6765\n")) /\
    fixture_run symbolic_file vec strategy history =
      SOME (send strategy history (ascii "[blue green blue]\n") (ascii "[blue green blue]\n"))
Proof
  `symbolic_file <> fib_file` by EVAL_TAC >>
  simp[fixture_run_def,print_inputs,output_of_def,printed_lines,print_protocol]
QED

val _ = export_theory();
