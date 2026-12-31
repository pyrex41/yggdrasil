open HolKernel Parse boolLib bossLib listTheory alistTheory preservationTheory;
val _ = new_theory "machine";

(* Program counters name typed instructions. Dispatch consumes the actual
   slot, checks arity and transfers the saved environment. *)
Datatype:
  instr = Local action num | Invoke num num num | Return | Raise num
        | Protect num num | Exchange num num | Stop
End

Datatype:
  config = <| pc : num; env : num list; mem : store;
              stack : (num # num list) list; traps : (num # num list) list |>
End

Datatype:
  event = Silent | Seen (datum option list) | IO num num | Fault num | Done
End

Definition jump_def:
  jump k n m =
    case metadata$get_prop k m.mem.buckets n 0 of
      SOME (Proc body ar captured) => SOME (body,ar,captured)
    | _ => NONE
End

Definition tick_def:
  tick code idx hide cut reply m =
    case code m.pc of
      Local a next =>
        (Seen (observe idx a m.mem),
         SOME (m with <| pc := next; mem := step idx hide cut a m.mem |>))
    | Invoke k argc next =>
        (case jump idx k m of
           NONE => (Fault 0,NONE)
         | SOME (body,ar,captured) =>
             if ar = argc then
               (Silent,SOME (m with <| pc := body; env := captured;
                            stack := (next,m.env)::m.stack |>))
             else (Fault 1,NONE))
    | Return =>
        (case m.stack of [] => (Done,NONE)
         | (dest,e)::rest => (Silent,SOME (m with <| pc := dest; env := e; stack := rest |>)))
    | Raise err =>
        (case m.traps of [] => (Fault err,NONE)
         | (dest,e)::rest => (Silent,SOME (m with <| pc := dest; env := err::e; traps := rest |>)))
    | Protect handler next =>
        (Silent,SOME (m with <| pc := next; traps := (handler,m.env)::m.traps |>))
    | Exchange request next =>
        (IO request reply,SOME (m with <| pc := next; env := reply::m.env |>))
    | Stop => (Done,NONE)
End

Definition safe_def:
  (safe see keep (Local (Fail n) next) <=> F) /\
  (safe see keep (Local a next) <=> admitted see keep a) /\
  (safe see keep (Invoke k argc next) <=> keep k) /\
  (safe see keep _ <=> T)
End

Definition paired_def:
  paired idx see keep m n <=>
    m.pc = n.pc /\ m.env = n.env /\ m.stack = n.stack /\ m.traps = n.traps /\
    boot_state_rel idx see keep m.mem n.mem
End

Theorem delayed_jump:
  paired idx see keep m n /\ keep k ==> jump idx k m = jump idx k n
Proof
  rw[jump_def,paired_def] >>
  `metadata$get_prop idx m.mem.buckets k 0 = metadata$get_prop idx n.mem.buckets k 0`
    by metis_tac[observable_lookup_agreement] >> simp[]
QED

Theorem local_admitted:
  safe see keep (Local a next) ==> admitted see keep a
Proof Cases_on `a` >> simp[safe_def]
QED

Theorem lockstep:
  paired idx see keep m n /\ safe see keep (code m.pc) ==>
    let l = tick code idx F (K F) reply m;
        r = tick code idx (~see) (\k. ~keep k) reply n in
    FST l = FST r /\ OPTREL (paired idx see keep) (SND l) (SND r)
Proof
  strip_tac >>
  `n.pc = m.pc /\ n.stack = m.stack /\ n.traps = m.traps` by fs[paired_def] >>
  simp[tick_def] >> Cases_on `code m.pc` >> fs[] >-
   (drule local_admitted >> fs[paired_def] >> metis_tac[step_preserved,read_preserved]) >-
   (fs[safe_def] >>
    `jump idx n' m = jump idx n' n` by metis_tac[delayed_jump] >>
    simp[] >> BasicProvers.EVERY_CASE_TAC >> fs[paired_def]) >>
  BasicProvers.EVERY_CASE_TAC >> fs[paired_def]
QED

(* Compare all finite prefixes, including silent progress and termination.
   The environment chooses a reply from the common history and request. *)
Definition prefix_def:
  (prefix 0 code idx hide cut oracle hist state = []) /\
  (prefix (SUC fuel) code idx hide cut oracle hist state =
    case state of NONE => []
    | SOME m =>
       let reply = (case code m.pc of Exchange req next => oracle hist req | _ => 0);
           res = tick code idx hide cut reply m
       in FST res :: prefix fuel code idx hide cut oracle (FST res::hist) (SND res))
End

Theorem adaptive_prefix:
  (!p. safe see keep (code p)) ==>
  !fuel hist left right. OPTREL (paired idx see keep) left right ==>
    prefix fuel code idx F (K F) oracle hist left =
    prefix fuel code idx (~see) (\k. ~keep k) oracle hist right
Proof
  strip_tac >> Induct >> simp[prefix_def] >>
  rpt gen_tac >> Cases_on `left` >> Cases_on `right` >> simp[] >>
  strip_tac >>
  `x'.pc = x.pc` by fs[paired_def] >>
  `!reply. FST (tick code idx F (K F) reply x) =
           FST (tick code idx (~see) (\k. ~keep k) reply x') /\
           OPTREL (paired idx see keep) (SND (tick code idx F (K F) reply x))
             (SND (tick code idx (~see) (\k. ~keep k) reply x'))`
     by metis_tac[SIMP_RULE (srw_ss()) [] lockstep] >>
  simp[] >> metis_tac[]
QED

val _ = export_theory();
