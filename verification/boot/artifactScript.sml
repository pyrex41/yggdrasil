open HolKernel Parse boolLib bossLib listTheory stringTheory bootTheory windowTheory;
val _ = new_theory "artifact";

(* Independent trusted ML adapter. Parse the raw writer output again without
   using any Shen-supplied offsets to locate actions. *)
fun readAll path =
  let val f = TextIO.openIn path
  in TextIO.inputAll f before TextIO.closeIn f end;
fun check true = () | check false = raise Fail "unexpected canonical bytes";
val header = "(defun shen.initialise () ";
fun parse kernel =
 let fun at i = String.sub(kernel,i)
     fun starts i s = String.substring(kernel,i,size s) = s
     fun finish i depth quoted =
       case (at i,quoted) of
         (#"\"",_) => finish (i+1) depth (not quoted)
       | (#"(",false) => finish (i+1) (depth+1) false
       | (#")",false) => if depth=1 then i+1 else finish (i+1) (depth-1) false
       | _ => finish (i+1) depth quoted
     fun definitions i 0 = (check(starts i header); i + size header)
       | definitions i n =
          let val _ = check(starts i "(defun " andalso not(starts i header))
              val j = finish i 0 false
          in check(starts j "\n\n"); definitions (j+2) (n-1) end
     fun span i j = String.substring(kernel,i,j-i)
     fun walk i depth =
       let val more = starts i "(do "
           val a = if more then i+4 else i
           val _ = check(at a = #"(")
           val b = finish a 0 false
           val rest = if more then (check(at b = #" "); walk (b+1) (depth+1))
                      else (check(String.extract(kernel,b,NONE) =
                              String.implode(List.tabulate(depth,fn _ => #")")) ^ "\n\n"); [])
       in (a,b,span a b)::rest end
 in walk (definitions 0 738) 1 end;

fun classify s =
 case String.tokens Char.isSpace (String.substring(s,1,size s - 2)) of
   ["set",k,v] => if List.all Char.isDigit (String.explode v)
                  then "write " ^ k ^ " " ^ v else "opaque"
 | ["value",k] => "read " ^ k
 | _ => "opaque";
fun row (a,b,s) = Int.toString a ^ " " ^ Int.toString b ^ " " ^ classify s ^ "\n";
fun inspect name =
 let val bytes = readAll (name ^ ".kl")
     val rows = parse bytes
 in check(String.concat(map row rows) = readAll(name ^ ".spans")); (bytes,rows) end;
val (base,original) = inspect "fib";
val (other,_) = inspect "symbolic";
val (fixture,changed) = inspect "positive";
val _ = check(base = other andalso length original = 397 andalso length changed = 398);
val (a,b,x) = List.nth(changed,5);
val (c,_,y) = List.nth(changed,6);
val _ = check(c=b+5 andalso String.substring(fixture,a-4,4)="(do " andalso
              String.substring(fixture,b,1)=" " andalso
              String.substring(fixture,0,a-4) ^ String.substring(fixture,b+1,size fixture-b-4) ^ "\n\n" = base);
val _ = check(readAll "steps" = "drop keep\n");
val raw = listSyntax.mk_list(map stringSyntax.fromMLstring [x,y],stringSyntax.string_ty);
val _ = save_thm("decoded_pair",prove(
  “MAP decodeWrite ^raw = MAP SOME [Write 0 7; Write 0 0]”, EVAL_TAC));
val _ = save_thm("pair_replay",MATCH_MP accepted_replay (SPEC “[0:num]” (CONJUNCT2 fixture_decodes)));
val _ = save_thm("pair_observations",MATCH_MP replay_preserves_observations
  (DB.fetch "artifact" "pair_replay"));
val tx = stringSyntax.fromMLstring x;
val ty = stringSyntax.fromMLstring y;
val operands = prove(
  “decodeWrite ^tx = SOME (Write 0 7) /\ decodeWrite ^ty = SOME (Write 0 0)”,
  EVAL_TAC);
val _ = save_thm("artifact_context",MATCH_MP decoded_set_context operands);
val _ = export_theory();
