(* A small port that meets the assumptions, and a real program run on it.
   It shows that the theorem is not vacuous, and that the model of KLambda
   prints what the program prints. *)
open HolKernel Parse boolLib bossLib listTheory stringTheory pairTheory
     combinTheory ASCIInumbersTheory ASCIInumbersLib closedModelTheory closedCheckTheory
     closedNamesTheory closedPrograms0Theory closedPrograms1Theory
     closedPrograms2Theory closedPrograms3Theory;
val _ = new_theory "closedExample";

(* The world is the output so far. Out marks what this port does not do. *)
Definition port_def:
  port p vs (w:string) =
    let yes b = (Val (Atom (LBool b)),w); str s = (Val (Atom (LStr s)),w);
        num n = (Val (Atom (LNum (num_to_dec_string n))),w)
    in case vs of
    | [a] =>
        if p = "absvector?" \/ p = "char-stream?" then yes F
        else if p = "cons?" then yes (case a of Pair x y => T | _ => F)
        else if p = "string?" then yes (case a of Atom (LStr s) => T | _ => F)
        else if p = "number?" then yes (case a of Atom (LNum s) => T | _ => F)
        else if p = "hd" then
          (case a of Pair x y => (Val x,w) | _ => (Err (Exn "hd"),w))
        else if p = "tl" then
          (case a of Pair x y => (Val y,w) | _ => (Err (Exn "tl"),w))
        else if p = "str" then
          (case a of Atom (LNum s) => str s | Atom (LSym s) => str s
                   | Atom (LBool T) => str "true"
                   | Atom (LBool F) => str "false"
                   | Atom (LStr s) => str ("\"" ++ s ++ "\"")
                   | _ => (Out,w))
        else if p = "tlstr" then
          (case a of Atom (LStr (c::s)) => str s | _ => (Err (Exn "tlstr"),w))
        else if p = "string->n" then
          (case a of Atom (LStr (c::s)) => num (ORD c)
                   | _ => (Err (Exn "string->n"),w))
        else if p = "simple-error" then
          (case a of Atom (LStr s) => (Err (Exn s),w) | _ => (Out,w))
        else (Out,w)
    | [a;b] =>
        if p = "cons" then (Val (Pair a b),w)
        else if p = "=" then yes (a = b)
        else if p = "cn" then
          (case (a,b) of (Atom (LStr s),Atom (LStr t)) => str (s ++ t)
                       | _ => (Err (Exn "cn"),w))
        else if p = "pos" then
          (case (a,b) of
           | (Atom (LStr s),Atom (LNum n)) =>
               (case DROP (num_from_dec_string n) s of
                | c::rest => str [c] | [] => (Err (Exn "pos"),w))
           | _ => (Err (Exn "pos"),w))
        else if p = "+" then
          (case (a,b) of
           | (Atom (LNum m),Atom (LNum n)) =>
               num (num_from_dec_string m + num_from_dec_string n)
           | _ => (Err (Exn "+"),w))
        else if p = "write-byte" then
          (case a of Atom (LNum n) =>
             (Val a, w ++ [CHR (num_from_dec_string n MOD 256)])
           | _ => (Err (Exn "write-byte"),w))
        else (Out,w)
    | _ => (Out,w)
End

Theorem port_is_ok:
  port_ok c port
Proof
  simp[port_ok_def] >> rpt gen_tac >> rpt conj_tac
  >- (rpt gen_tac >> strip_tac >> simp[port_def] >>
      Cases_on `vs` >> fs[] >> Cases_on `t` >> fs[]
      >- (Cases_on `h` >> fs[clean_def] >> TRY (Cases_on `l`) >>
          rw[] >> fs[clean_def] >>
          BasicProvers.EVERY_CASE_TAC >> fs[clean_def] >>
      rpt BasicProvers.VAR_EQ_TAC >> simp[clean_def]) >>
      Cases_on `t'` >> fs[] >>
      Cases_on `h` >> fs[clean_def] >> TRY (Cases_on `l`) >>
      Cases_on `h'` >> fs[clean_def] >> TRY (Cases_on `l`) >>
      TRY (Cases_on `l'`) >> rw[] >> fs[clean_def] >>
      BasicProvers.EVERY_CASE_TAC >> fs[clean_def] >>
      rpt BasicProvers.VAR_EQ_TAC >> simp[clean_def])
  >- simp[port_def]
  >> rpt gen_tac >> strip_tac >> simp[port_def] >>
  Cases_on `v` >> simp[] >> Cases_on `l` >> simp[] >>
  Cases_on `b` >> simp[]
QED

Definition start_def:
  start = ("*stinput*" =+ SOME (Opaque 0)) (("*stoutput*" =+ SOME (Opaque 1))
    (("*hush*" =+ SOME (Atom (LBool F)))
     (("*maximum-print-sequence-size*" =+ SOME (Atom (LNum "20")))
      (\g. NONE))))
End

fun output tm = EVAL ``let (r,(t,w)) = ^tm in (r,w)``;
val _ = computeLib.add_funs [APPLY_UPDATE_THM];

Theorem hello_full =
  output ``run_full port (\x t. t) p_hello_kernel 40 p_hello_program (start,"")``
Theorem hello_slice =
  output ``run_slice port (p_hello_kept ++ defs p_hello_program) 40
             p_hello_program (start,"")``
Theorem partial_full =
  output ``run_full port (\x t. t) p_partial_kernel 60 p_partial_program
             (start,"")``
Theorem partial_slice =
  output ``run_slice port (p_partial_kept ++ defs p_partial_program) 60
             p_partial_program (start,"")``

val _ = List.app (fn th => (print_thm th; print "\n"))
  [hello_full,hello_slice,partial_full,partial_slice];

(* ------------------------------ refusals ------------------------------ *)

(* The same program with one thing wrong each time. *)
fun refused kept program =
  let val th = EVAL ``check ("f"::kernel_names) prims [] [] constants
                        p_partial_kernel (^kept ++ defs ^program)
                        p_partial_cert ^program``
  in if aconv (rhs (concl th)) F then th else raise Fail "not refused" end;

Theorem accepted_unchanged = EQT_ELIM (EVAL
  ``check ("f"::kernel_names) prims [] [] constants p_partial_kernel
      (p_partial_kept ++ defs p_partial_program) p_partial_cert
      p_partial_program``)
Theorem refuses_missing_function =
  refused ``FILTER (\(f,d). f <> "shen.atom->str") p_partial_kept``
          ``p_partial_program``
Theorem refuses_changed_body =
  refused ``("shen.app",["X";"Y";"Z"],Var "Y")::p_partial_kept``
          ``p_partial_program``
Theorem refuses_call_before_definition =
  refused ``p_partial_kept`` ``REVERSE p_partial_program``
Theorem refuses_name_as_value =
  refused ``p_partial_kept``
          ``Def "f" ["V2"] (Lit (LSym "hd"))::TL p_partial_program``
Theorem refuses_intern =
  refused ``p_partial_kept``
          ``Def "f" ["V2"] (Prim "intern" [Var "V2"])::TL p_partial_program``
Theorem refuses_unassigned_global =
  refused ``p_partial_kept``
          ``Def "f" ["V2"] (Value "*memo*")::TL p_partial_program``

(* ------------------------------ the audit ------------------------------ *)

(* Every theorem comes from HOL4's rules and its standard axioms alone. *)
val theories = ["closedModel","closed","closedCheck","closedNames",
  "closedPrograms0","closedPrograms1","closedPrograms2","closedPrograms3"];
val _ = List.app (fn thy =>
  (if null (DB.axioms thy) then () else raise Fail ("axiom in " ^ thy);
   List.app (fn (name,th) =>
     if fst (Tag.dest_tag (Thm.tag th)) = ["DISK_THM"] then ()
     else raise Fail ("unproved step in " ^ name)) (DB.theorems thy)))
  theories;
val programs = List.concat (map (fn thy =>
  List.filter (String.isSuffix "_checked" o fst) (DB.theorems thy)) theories);
val _ = print ("CHECKED " ^ Int.toString (length programs) ^ " programs\n");

val _ = export_theory();
