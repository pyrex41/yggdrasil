open HolKernel Parse boolLib bossLib listTheory stringTheory optionTheory
     bytesTheory chainTheory printerTheory;
val _ = new_theory "application";

(* First-order unary expression fragment. Bindings are positional. *)
Datatype:
  expr = Param | Zero | One | Two | Twenty | Red | Green | Blue | Null
       | Recur expr | Head expr | TailOf expr | IsPair expr
       | Pair expr expr | Plus expr expr | Minus expr expr | Equal expr expr
       | Both expr expr | When expr expr expr | Otherwise expr | Partial
End

Definition word_def:
  word s = Atom (Word (ascii s))
End
Definition quoted_def:
  quoted s = Atom (Quoted (ascii s))
End
Definition unary_def:
  unary f x = Group (word f) (More x Close)
End
Definition binary_def:
  binary f x y = Group (word f) (More x (More y Close))
End
Definition clauses_def:
  (clauses (Group h t) = More h t) /\
  (clauses _ = Close)
End

Definition emit_def:
  (emit f Param = word "V2") /\
  (emit f Zero = word "0") /\
  (emit f One = word "1") /\
  (emit f Two = word "2") /\
  (emit f Twenty = word "20") /\
  (emit f Red = word "red") /\
  (emit f Green = word "green") /\
  (emit f Blue = word "blue") /\
  (emit f Null = Empty) /\
  (emit f (Recur x) = unary f (emit f x)) /\
  (emit f (Head x) = unary "hd" (emit f x)) /\
  (emit f (TailOf x) = unary "tl" (emit f x)) /\
  (emit f (IsPair x) = unary "cons?" (emit f x)) /\
  (emit f (Pair x y) = binary "cons" (emit f x) (emit f y)) /\
  (emit f (Plus x y) = binary "+" (emit f x) (emit f y)) /\
  (emit f (Minus x y) = binary "-" (emit f x) (emit f y)) /\
  (emit f (Equal x y) = binary "=" (emit f x) (emit f y)) /\
  (emit f (Both x y) = binary "and" (emit f x) (emit f y)) /\
  (emit f (When c x rest) =
    Group (Group (emit f c) (More (emit f x) Close)) (clauses (emit f rest))) /\
  (emit f (Otherwise x) =
    Group (Group (word "true") (More (emit f x) Close)) Close) /\
  (emit f Partial = unary "simple-error" (quoted "partial function substitute"))
End

Definition program_def:
  program f body input prefix =
    let def = Group (word "defun") (More (word f)
                (More (Group (word "V2") Close)
                 (More (Group (word "cond") (clauses (emit f body))) Close)));
        printed = Group (word "shen.app")
          (More (unary f (emit f input)) (More (quoted "\n") (More (word "shen.a") Close)));
        msg = if prefix = "" then printed else binary "cn" (quoted prefix) printed
    in [def; binary "pr" msg (Group (word "stoutput") Close)]
End

Definition fib_body_def:
  fib_body = When (Equal Zero Param) Zero (When (Equal One Param) One
    (Otherwise (Plus (Recur (Minus Param One)) (Recur (Minus Param Two)))))
End
Definition sub_body_def:
  sub_body = When (Equal Null Param) Null
    (When (Both (IsPair Param) (Equal Red (Head Param))) (Pair Blue (Recur (TailOf Param)))
      (When (IsPair Param) (Pair (Head Param) (Recur (TailOf Param))) (Otherwise Partial)))
End
Definition sub_input_def:
  sub_input = Pair Red (Pair Green (Pair Red Null))
End
Definition fib_file_def:
  fib_file = ascii "(defun fib (V2) (cond ((= 0 V2) 0) ((= 1 V2) 1) (true (+ (fib (- V2 1)) (fib (- V2 2))))))\n\n(pr (cn \"fib 20 = \" (shen.app (fib 20) \"\n\" shen.a)) (stoutput))\n\n"
End
Definition symbolic_file_def:
  symbolic_file = ascii "(defun substitute (V2) (cond ((= () V2) ()) ((and (cons? V2) (= red (hd V2))) (cons blue (substitute (tl V2)))) ((cons? V2) (cons (hd V2) (substitute (tl V2)))) (true (simple-error \"partial function substitute\"))))\n\n(pr (shen.app (substitute (cons red (cons green (cons red ())))) \"\n\" shen.a) (stoutput))\n\n"
End

Theorem application_bytes:
  decoded [Mark 10;Mark 10] fib_file (program "fib" fib_body Twenty "fib 20 = ") /\
  decoded [Mark 10;Mark 10] symbolic_file (program "substitute" sub_body sub_input "")
Proof
  `fib_file = render (print_forms [Mark 10;Mark 10] (program "fib" fib_body Twenty "fib 20 = "))`
    by EVAL_TAC >>
  `symbolic_file = render (print_forms [Mark 10;Mark 10] (program "substitute" sub_body sub_input ""))`
    by EVAL_TAC >>
  ASM_REWRITE_TAC[] >> conj_tac >> irule readback >> EVAL_TAC
QED

Definition boolean_def:
  boolean b = Symbol (if b then "true" else "false")
End

Definition eval_expr_def:
  (eval_expr recfn v Param = SOME v) /\
  (eval_expr recfn v Zero = SOME (Number 0)) /\
  (eval_expr recfn v One = SOME (Number 1)) /\
  (eval_expr recfn v Two = SOME (Number 2)) /\
  (eval_expr recfn v Twenty = SOME (Number 20)) /\
  (eval_expr recfn v Red = SOME (Symbol "red")) /\
  (eval_expr recfn v Green = SOME (Symbol "green")) /\
  (eval_expr recfn v Blue = SOME (Symbol "blue")) /\
  (eval_expr recfn v Null = SOME Nil) /\
  (eval_expr recfn v Partial = NONE) /\
  (eval_expr recfn v (Recur x) = OPTION_BIND (eval_expr recfn v x) recfn) /\
  (eval_expr recfn v (Head x) =
    case eval_expr recfn v x of SOME (Cell h t) => SOME h | _ => NONE) /\
  (eval_expr recfn v (TailOf x) =
    case eval_expr recfn v x of SOME (Cell h t) => SOME t | _ => NONE) /\
  (eval_expr recfn v (IsPair x) =
    case eval_expr recfn v x of NONE => NONE | SOME (Cell h t) => SOME (boolean T)
      | _ => SOME (boolean F)) /\
  (eval_expr recfn v (Pair x y) =
    OPTION_BIND (eval_expr recfn v x) (\a. OPTION_MAP (Cell a) (eval_expr recfn v y))) /\
  (eval_expr recfn v (Plus x y) =
    case (eval_expr recfn v x,eval_expr recfn v y) of
      (SOME (Number a),SOME (Number b)) => SOME (Number (a+b)) | _ => NONE) /\
  (eval_expr recfn v (Minus x y) =
    case (eval_expr recfn v x,eval_expr recfn v y) of
      (SOME (Number a),SOME (Number b)) => if b <= a then SOME (Number (a-b)) else NONE
      | _ => NONE) /\
  (eval_expr recfn v (Equal x y) =
    OPTION_BIND (eval_expr recfn v x)
      (\a. OPTION_MAP (\b. boolean (a=b)) (eval_expr recfn v y))) /\
  (eval_expr recfn v (Both x y) =
    case eval_expr recfn v x of
      SOME b => if b = boolean T then eval_expr recfn v y else
                if b = boolean F then SOME b else NONE
    | NONE => NONE) /\
  (eval_expr recfn v (When c x rest) =
    case eval_expr recfn v c of
      SOME b => if b = boolean T then eval_expr recfn v x else
                if b = boolean F then eval_expr recfn v rest else NONE
    | NONE => NONE) /\
  (eval_expr recfn v (Otherwise x) = eval_expr recfn v x)
End

Definition invoke_def:
  (invoke 0 body x = NONE) /\
  (invoke (SUC n) body x = eval_expr (invoke n body) x body)
End

Theorem invoke_fib:
  !fuel n. n < fuel ==> invoke fuel fib_body (Number n) = SOME (Number (fib n))
Proof
  Induct >> simp[] >> gen_tac >> strip_tac >>
  once_rewrite_tac[invoke_def] >>
  Cases_on `n = 0` >- (rw[] >> EVAL_TAC) >>
  Cases_on `n = 1` >- (rw[] >> EVAL_TAC) >>
  `n - 1 < fuel /\ n - 2 < fuel /\ 1 <= n /\ 2 <= n /\ ~(n < 2)` by decide_tac >>
  once_rewrite_tac[fib_def] >>
  fs[fib_body_def,eval_expr_def,boolean_def]
QED

Theorem invoke_sub:
  !fuel v y. invoke fuel sub_body v = SOME y ==> substitute v = SOME y
Proof
  Induct >> simp[invoke_def] >> Cases >> simp[sub_body_def,eval_expr_def,boolean_def,substitute_def] >>
  rpt gen_tac >> BasicProvers.EVERY_CASE_TAC >> fs[sub_body_def] >> metis_tac[]
QED

Definition printed_def:
  printed fuel body input =
    OPTION_BIND (eval_expr (\x. NONE) Nil input) (invoke fuel body)
End

Theorem print_inputs:
  printed 21 fib_body Twenty = SOME (Number 6765) /\
  printed 4 sub_body sub_input =
    SOME (Cell (Symbol "blue") (Cell (Symbol "green") (Cell (Symbol "blue") Nil)))
Proof
  conj_tac >-
    (simp[printed_def,eval_expr_def,invoke_fib] >> metis_tac[fixtures]) >>
  EVAL_TAC
QED

Theorem plain_print:
  (!fuel y. printed fuel sub_body sub_input = SOME y ==> !a. ~visited y (Vector a)) /\
  (!fuel y. 20 < fuel /\ printed fuel fib_body Twenty = SOME y ==> !a. ~visited y (Vector a))
Proof
  conj_tac >-
    (simp[printed_def,sub_input_def,eval_expr_def] >> rpt strip_tac >>
     drule invoke_sub >> metis_tac[substitution_print,plain_data_def]) >>
  simp[printed_def,eval_expr_def] >> rpt strip_tac >>
  metis_tac[invoke_fib,optionTheory.SOME_11,fibonacci_print]
QED

(* Only the two checked encodings are whitelisted. No claim of a generic
   inverse for emit, which can represent ill-formed clauses. *)
Definition print_slice_def:
  print_slice bs fuel result <=>
    (decoded [Mark 10;Mark 10] bs (program "fib" fib_body Twenty "fib 20 = ") /\
     20 < fuel /\ printed fuel fib_body Twenty = SOME result) \/
    (decoded [Mark 10;Mark 10] bs (program "substitute" sub_body sub_input "") /\
     printed fuel sub_body sub_input = SOME result)
End

Theorem bounded_print_safe:
  print_slice bs fuel result ==>
    (bs = fib_file \/ bs = symbolic_file) /\ !a. ~visited result (Vector a)
Proof
  simp[print_slice_def] >>
  metis_tac[application_bytes,decoded_roundtrip,plain_print]
QED

Theorem both_slices:
  print_slice fib_file 21 (Number 6765) /\
  print_slice symbolic_file 4
    (Cell (Symbol "blue") (Cell (Symbol "green") (Cell (Symbol "blue") Nil)))
Proof
  simp[print_slice_def,application_bytes,print_inputs]
QED

val _ = export_theory();
