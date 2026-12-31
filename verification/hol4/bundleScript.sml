open HolKernel Parse boolLib bossLib validationTheory;
val _ = new_theory "bundle";

(* Trusted adapter for the pinned canonical writer. Compare complete byte
   spans and give each full definition a distinct symbolic body. The theorem
   is parametric in the bodies. No supplied bytes are interpreted as ML. *)
fun rows file =
  let val ins = TextIO.openIn file
      fun loop acc = case TextIO.inputLine ins of
        NONE => (TextIO.closeIn ins; rev acc)
      | SOME line =>
        if String.isPrefix "(defun " line then
          loop ((hd (String.tokens Char.isSpace (String.extract(line,7,NONE))),[line])::acc)
        else case acc of
          [] => raise Fail "unexpected header"
        | (name,lines)::rest => loop ((name,line::lines)::rest)
  in loop [] end;

val [base,keep,drop] = CONJUNCTS deletes_rules;
val empty = prove(
  “deletes ([]:(string # num) list) [] []”,ACCEPT_TAC (PART_MATCH I base “deletes ([]:(string # num) list) [] []”));
fun replay [] [] _ = empty
  | replay ((r as (name,_))::rs) ys i =
    let val key = stringSyntax.fromMLstring name
        val body = mk_var("body" ^ Int.toString i, numSyntax.num)
    in if not (null ys) andalso r = hd ys
       then MATCH_MP (ISPEC (pairSyntax.mk_pair(key,body)) keep)
                     (replay rs (tl ys) (i+1))
       else MATCH_MP (ISPECL [key,body] drop) (replay rs ys (i+1))
    end
  | replay _ _ _ = raise Fail "insertion, reorder or changed body";
val full = rows "full.kl";
val reduced = rows "reduced.kl";
val _ = if length full = 739 andalso length reduced < length full
        then () else raise Fail "wrong export";
val witness = replay full reduced 0;
val _ = save_thm ("bundle_deletes", witness);
val _ = save_thm ("bundle_lookup", MATCH_MP lookup_outside_drop witness);
val _ = save_thm ("bundle_trace", MATCH_MP lookup_trace_preserved witness);
val _ = export_theory();
