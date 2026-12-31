open HolKernel Parse boolLib bossLib listTheory chainTheory;
val _ = new_theory "output";

(* One fixed output stream. A strategy sees every previous request and
   response before it answers the current byte. Waiting has no response. *)
Datatype:
  answer = Ack | Err num | Waiting
End
Datatype:
  event = Request num | Success | Error num
End
Datatype:
  finish = Returned (num list) | Raised num | Blocked | OutOfFuel
End

Definition send_def:
  (send strategy history original [] = (history,Returned original)) /\
  (send strategy history original (b::bs) =
    case strategy history b of
      Ack => send strategy (history ++ [Request b; Success]) original bs
    | Err e => (history ++ [Request b; Error e],Raised e)
    | Waiting => (history ++ [Request b],Blocked))
End

(* Model pos followed by string->n. The terminal out-of-bounds exception
   becomes shen.eos. Assumes all in-range conversions succeed. *)
Definition at_byte_def:
  at_byte bs i = case DROP i bs of [] => NONE | b::rest => SOME b
End

Definition write_loop_def:
  (write_loop 0 strategy history bs b i = (history,OutOfFuel)) /\
  (write_loop (SUC n) strategy history bs NONE i = (history,Returned bs)) /\
  (write_loop (SUC n) strategy history bs (SOME b) i =
    case strategy history b of
      Ack => write_loop n strategy (history ++ [Request b; Success])
               bs (at_byte bs i) (SUC i)
    | Err e => (history ++ [Request b; Error e],Raised e)
    | Waiting => (history ++ [Request b],Blocked))
End

Theorem advance:
  !i bs b rest. DROP i bs = b::rest ==> DROP (SUC i) bs = rest
Proof
  Induct >> Cases >> simp[]
QED

Theorem loop_exact:
  !rest bs i history n.
    DROP i bs = rest /\ LENGTH rest < n ==>
    write_loop n strategy history bs (at_byte bs i) (SUC i) =
    send strategy history bs rest
Proof
  Induct >> rpt gen_tac >> Cases_on `n` >> simp_tac arith_ss [LENGTH] >> strip_tac >>
  simp[Once at_byte_def,write_loop_def,send_def] >>
  Cases_on `strategy history h` >> simp[] >>
  first_x_assum irule >> simp[] >> metis_tac[advance]
QED

Definition print_bytes_def:
  print_bytes hush strategy history bs =
    if hush then (history,Returned bs)
    else write_loop (SUC (LENGTH bs)) strategy history bs (at_byte bs 0) 1
End

Theorem print_protocol:
  !hush strategy history bs.
    print_bytes hush strategy history bs =
      if hush then (history,Returned bs) else send strategy history bs bs
Proof
  rw[print_bytes_def] >> rewrite_tac[arithmeticTheory.ONE] >>
  irule loop_exact >> simp[]
QED

Theorem all_acknowledged:
  !bs h original.
    send (\_ _. Ack) h original bs =
    (h ++ FLAT (MAP (\b. [Request b;Success]) bs),Returned original)
Proof
  Induct >> simp[send_def]
QED

Theorem no_fuel_failure:
  !bs history original. SND (send strategy history original bs) <> OutOfFuel
Proof
  Induct >> simp[send_def] >> rpt gen_tac >>
  Cases_on `strategy history h` >> simp[]
QED

Theorem adaptive_examples:
  print_bytes F (\history b. if history = [] then Ack else Err 7) [] [65;66;67] =
    ([Request 65;Success;Request 66;Error 7],Raised 7) /\
  print_bytes F (\history b. if b = 66 then Waiting else Ack) [] [65;66;67] =
    ([Request 65;Success;Request 66],Blocked) /\
  print_bytes T (\_ _. Err 7) [] [65;66] = ([],Returned [65;66]) /\
  print_bytes F (\_ _. Waiting) [] [] = ([],Returned [])
Proof
  EVAL_TAC
QED

val _ = export_theory();
