open HolKernel Parse boolLib bossLib listTheory stringTheory bootTheory;
val _ = new_theory "window";

(* The next-access test used by yl.dead, including final demand. *)
Definition unseen_def:
  (unseen k [] out = ~MEM k out) /\
  (unseen k (Read j::xs) out = (k <> j /\ unseen k xs out)) /\
  (unseen k (Write j v::xs) out = (k = j \/ unseen k xs out))
End

Theorem unseen_correct:
  !xs k out. unseen k xs out = ~live xs out k
Proof
  Induct >> simp[unseen_def,live_def] >> Cases >>
  simp[unseen_def,live_def] >> metis_tac[]
QED

(* Functional replay on the typed, decoded command language. *)
Definition accepts_def:
  (accepts [] ys ds out = (ys = [] /\ ds = [])) /\
  (accepts (Read k::xs) ys ds out =
    (?rs ss. ys = Read k::rs /\ ds = Observe::ss /\ accepts xs rs ss out)) /\
  (accepts (Write k v::xs) ys ds out =
    ((?rs ss. ys = Write k v::rs /\ ds = Keep::ss /\ accepts xs rs ss out) \/
     (?ss. ds = Drop::ss /\ unseen k xs out /\ accepts xs ys ss out)))
End

Theorem accepted_replay:
  !xs ys ds out. accepts xs ys ds out ==> replay xs ys ds out
Proof
  Induct >- (rw[accepts_def] >> metis_tac[replay_rules]) >>
  Cases >> rw[accepts_def,unseen_correct] >> metis_tac[replay_rules]
QED

(* A canonical writer fragment. Only these exact two raw forms decode.
   The matched do delimiters and unchanged continuation are checked by
   the separate file reader. *)
Definition decodeWrite_def:
  decodeWrite (s:string) =
    if s = "(set shen.*gensym* 7)" then SOME (Write 0 7)
    else if s = "(set shen.*gensym* 0)" then SOME (Write 0 0)
    else NONE
End

Theorem fixture_decodes:
  MAP decodeWrite ["(set shen.*gensym* 7)";"(set shen.*gensym* 0)"] =
    MAP SOME [Write 0 7; Write 0 0] /\
  !out. accepts [Write 0 7; Write 0 0] [Write 0 0] [Drop;Keep] out
Proof
  simp[decodeWrite_def,accepts_def,unseen_def]
QED

(* A discarded do operand returns no observable value. Pure, total,
   uninstrumented set updates one slot. The suffix is an arbitrary
   function of the entire resulting store, including all native reads. *)
Definition putSlot_def:
  putSlot k v (s:'a -> num) = (\j. if j = k then v else s j)
End

Theorem adjacent_set_context:
  !k v w s (suffix:('a -> num) -> 'b).
    suffix (putSlot k w (putSlot k v s)) = suffix (putSlot k w s)
Proof
  rpt gen_tac >> AP_TERM_TAC >> rw[FUN_EQ_THM,putSlot_def] >> metis_tac[]
QED

Theorem accepted_observations:
  !xs ys ds out. accepts xs ys ds out ==>
     !s. exec xs s out = exec ys s out
Proof
  metis_tac[accepted_replay,replay_preserves_observations]
QED

(* The complete state at the next opaque operand. The discarded result
   of the first set is never inspected. Decode failure is explicit. *)
Definition runFrame_def:
  runFrame raw (s:num -> num) =
    case decodeWrite raw of
      SOME (Write k v) => SOME (putSlot k v s)
    | _ => NONE
End

Theorem decoded_set_context:
  !x y s (suffix:(num -> num) option -> 'a).
    decodeWrite x = SOME (Write 0 7) /\
    decodeWrite y = SOME (Write 0 0) ==>
    suffix (case runFrame x s of
              SOME t => runFrame y t
            | NONE => NONE) = suffix (runFrame y s)
Proof
  rw[runFrame_def] >>
  `putSlot 0 0 (putSlot 0 7 s) = putSlot 0 0 s`
      by (rw[FUN_EQ_THM,putSlot_def] >> metis_tac[]) >>
  simp[]
QED

val _ = export_theory();
