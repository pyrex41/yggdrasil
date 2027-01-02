(* The closed profile: KLambda, how it runs, and the rules. See README.md. *)
open HolKernel Parse boolLib bossLib listTheory alistTheory pairTheory
     optionTheory pred_setTheory arithmeticTheory
     stringTheory combinTheory;
val _ = new_theory "closedModel";

(* ------------------------------ KLambda ------------------------------ *)

(* `and`, `or` and `cond` are written with If. Call names its function.
   Thaw is the one application to no argument. MatchFail is the kernel's
   call of shen.f-error with the name of the function that failed. *)
Datatype:
  lit = LNum string | LStr string | LBool bool | LNil | LSym string
End

Datatype:
  exp = Lit lit
      | Var string
      | Prim string (exp list)
      | Call string (exp list)
      | App exp exp
      | Thaw exp
      | If exp exp exp
      | Let string exp exp
      | Lam string exp
      | Freeze exp
      | Trap exp exp
      | Set string exp
      | Value string
      | MatchFail string
End

(* Opaque stands for anything a port keeps to itself, such as a stream. *)
Datatype:
  val = Atom lit
      | Pair val val
      | Exn string
      | Opaque num
      | Clo ((string # val) list) string exp
      | Frz ((string # val) list) exp
End

(* Stuck: the code is missing something it needs. No program can catch it.
   Out: the run did something the guarantee excludes.
   Timeout: the bound on nested calls was reached. *)
Datatype:
  res = Val 'a | Err val | Stuck | Out | Timeout
End

Datatype:
  act = Run ((string # val) list) exp | Ret val | Bad
End

Definition curry_def:
  curry [] b = b /\
  curry (p::ps) b = Lam p (curry ps b)
End

(* Applying a symbol looks up the function it names, as full Shen does. *)
Definition act_def:
  act E (Clo env x b) v = Run ((x,v)::env) b /\
  act E (Atom (LSym f)) v =
    (case ALOOKUP E f of
     | SOME ([p],b) => Run [(p,v)] b
     | SOME (p::q::ps,b) => Ret (Clo [(p,v)] q (curry ps b))
     | _ => Bad) /\
  act E _ v = Bad
End

(* A state is the globals and the outside world. The world is any type: it
   holds the input still to be read and the output written. P gives the
   port's primitives. In the full kernel a failed match inside the kernel
   prompts the user, which the guarantee excludes. *)
Definition eval_def:
  eval P full E k env (Lit l) (t,w) = (Val (Atom l),(t,w)) /\
  eval P full E k env (Var x) (t,w) =
    (case ALOOKUP env x of
     | SOME v => (Val v,(t,w))
     | NONE => (Stuck,(t,w))) /\
  eval P full E k env (Prim p es) s =
    (case evals P full E k env es s of
     | (Val vs,(t,w)) => (let (r,w') = P p vs w in (r,(t,w')))
     | (Err e,s) => (Err e,s) | (Stuck,s) => (Stuck,s)
     | (Out,s) => (Out,s) | (Timeout,s) => (Timeout,s)) /\
  eval P full E k env (Call f es) s =
    (case evals P full E k env es s of
     | (Val vs,s) =>
         (case ALOOKUP E f of
          | NONE => (Stuck,s)
          | SOME (ps,b) =>
              if LENGTH ps <> LENGTH vs then (Stuck,s)
              else if k = 0 then (Timeout,s)
              else eval P full E (k-1) (ZIP (ps,vs)) b s)
     | (Err e,s) => (Err e,s) | (Stuck,s) => (Stuck,s)
     | (Out,s) => (Out,s) | (Timeout,s) => (Timeout,s)) /\
  eval P full E k env (App a b) s =
    (case eval P full E k env a s of
     | (Val f,s) =>
         (case eval P full E k env b s of
          | (Val v,s) =>
              (case act E f v of
               | Run env' c =>
                   if k = 0 then (Timeout,s)
                   else eval P full E (k-1) env' c s
               | Ret u => (Val u,s)
               | Bad => (Err (Exn "apply"),s))
          | r => r)
     | r => r) /\
  eval P full E k env (Thaw a) s =
    (case eval P full E k env a s of
     | (Val (Frz env' c),s) =>
         if k = 0 then (Timeout,s) else eval P full E (k-1) env' c s
     | (Val _,s) => (Err (Exn "thaw"),s)
     | r => r) /\
  eval P full E k env (If a b c) s =
    (case eval P full E k env a s of
     | (Val (Atom (LBool T)),s) => eval P full E k env b s
     | (Val (Atom (LBool F)),s) => eval P full E k env c s
     | (Val _,s) => (Err (Exn "if"),s)
     | r => r) /\
  eval P full E k env (Let x a b) s =
    (case eval P full E k env a s of
     | (Val v,s) => eval P full E k ((x,v)::env) b s
     | r => r) /\
  eval P full E k env (Lam x b) s = (Val (Clo env x b),s) /\
  eval P full E k env (Freeze b) s = (Val (Frz env b),s) /\
  eval P full E k env (Trap a h) s =
    (case eval P full E k env a s of
     | (Err e,s) =>
         (case eval P full E k env h s of
          | (Val f,s) =>
              (case act E f e of
               | Run env' c =>
                   if k = 0 then (Timeout,s)
                   else eval P full E (k-1) env' c s
               | Ret u => (Val u,s)
               | Bad => (Err (Exn "apply"),s))
          | r => r)
     | r => r) /\
  eval P full E k env (Set g a) s =
    (case eval P full E k env a s of
     | (Val v,(t,w)) => (Val v,((g =+ SOME v) t,w))
     | r => r) /\
  eval P full E k env (Value g) (t,w) =
    (case t g of
     | SOME v => (Val v,(t,w))
     | NONE => (Stuck,(t,w))) /\
  eval P full E k env (MatchFail f) s =
    (if full then Out else Err (Exn f), s) /\
  evals P full E k env [] s = (Val [],s) /\
  evals P full E k env (e::es) s =
    (case eval P full E k env e s of
     | (Val v,s) =>
         (case evals P full E k env es s of
          | (Val vs,s) => (Val (v::vs),s)
          | r => r)
     | (Err e,s) => (Err e,s) | (Stuck,s) => (Stuck,s)
     | (Out,s) => (Out,s) | (Timeout,s) => (Timeout,s))
Termination
  WF_REL_TAC `inv_image ($< LEX $<)
    (\x. case x of INL (P,full,E,k,env,e,s) => (k,exp_size e)
                 | INR (P,full,E,k,env,es,s) => (k,exp1_size es))` >> simp[]
End

(* ------------------------------ the rules ------------------------------ *)

(* names   every function name in the full system
   prims   the allowed primitives, with their number of arguments
   writes  globals the program assigns
   shared  those and the constants every program starts with
   ready   functions that can be reached, with their number of arguments
   assigned globals that surely have a value *)
Datatype:
  ctxt = <| names : string set; prims : string -> num option;
            writes : string set; shared : string set;
            ready : string -> num option; assigned : string set |>
End

Definition ok_def:
  ok c sc (Lit l) = (!f. l = LSym f ==> f NOTIN c.names) /\
  ok c sc (Var x) = MEM x sc /\
  ok c sc (Prim p es) = (c.prims p = SOME (LENGTH es) /\ oks c sc es) /\
  ok c sc (Call f es) = (c.ready f = SOME (LENGTH es) /\ oks c sc es) /\
  ok c sc (App a b) = (ok c sc a /\ ok c sc b) /\
  ok c sc (Thaw a) = ok c sc a /\
  ok c sc (If a b d) = (ok c sc a /\ ok c sc b /\ ok c sc d) /\
  ok c sc (Let x a b) = (ok c sc a /\ ok c (x::sc) b) /\
  ok c sc (Lam x b) = ok c (x::sc) b /\
  ok c sc (Freeze b) = ok c sc b /\
  ok c sc (Trap a h) = (ok c sc a /\ ok c sc h) /\
  ok c sc (Set g a) = (g IN c.writes /\ ok c sc a) /\
  ok c sc (Value g) = (g IN c.assigned) /\
  ok c sc (MatchFail f) = T /\
  oks c sc [] = T /\
  oks c sc (e::es) = (ok c sc e /\ oks c sc es)
End

(* A clean value holds no name of a function. *)
Definition clean_def:
  clean c (Atom l) = (!f. l = LSym f ==> f NOTIN c.names) /\
  clean c (Pair a b) = (clean c a /\ clean c b) /\
  clean c (Exn m) = T /\
  clean c (Opaque n) = T /\
  clean c (Clo env x b) = (ok c (x::MAP FST env) b /\ cleans c env) /\
  clean c (Frz env b) = (ok c (MAP FST env) b /\ cleans c env) /\
  cleans c [] = T /\
  cleans c (xv::env) = (clean2 c xv /\ cleans c env) /\
  clean2 c (x,v) = clean c v
End

(* The replaced kernel functions. The left side is the kernel's body and the
   right side is the slice's. *)
Inductive swap:
  (!sc e. swap sc e e) /\
  (!sc a a' b b' d d'.
     swap sc a a' /\ swap sc b b' /\ swap sc d d' ==>
     swap sc (If a b d) (If a' b' d')) /\
  (!sc x a b b'.
     MEM x sc /\ swap sc b b' ==>
     swap sc (If (Prim "absvector?" [Var x]) a b) b') /\
  (!sc x h.
     MEM x sc ==> swap sc (Trap (Prim "str" [Var x]) h) (Prim "str" [Var x]))
End

(* Every function that can be reached is present in both systems, and its
   body obeys the rules. *)
Definition sealed_def:
  sealed c E S' <=>
    (!f. ALOOKUP E f <> NONE ==> f IN c.names) /\
    (!f. ALOOKUP S' f <> NONE ==> f IN c.names) /\
    !f n. c.ready f = SOME n ==>
      ?ps b b'. ALOOKUP E f = SOME (ps,b) /\ ALOOKUP S' f = SOME (ps,b') /\
                LENGTH ps = n /\ swap ps b b' /\ ok c ps b'
End

Definition agree_def:
  agree c t t' <=>
    (!g. g IN c.shared ==> t g = t' g) /\
    (!g v. g IN c.shared /\ t g = SOME v ==> clean c v) /\
    (!g. g IN c.assigned ==> g IN c.shared /\ t g <> NONE)
End

(* What is assumed of the port. It holds for any choice of reachable
   functions, since a primitive cannot depend on that. *)
Definition port_ok_def:
  port_ok c P <=>
    !rd asg. let d = c with <| ready := rd; assigned := asg |> in
      (!p vs w. d.prims p = SOME (LENGTH vs) /\ EVERY (clean d) vs ==>
         case FST (P p vs w) of
         | Val v => clean d v | Err e => clean d e | Out => T
         | Stuck => F | Timeout => F) /\
      (!v w. clean d v ==> P "absvector?" [v] w = (Val (Atom (LBool F)),w)) /\
      (!v w e. clean d v ==> FST (P "str" [v] w) <> Err e)
End

(* ------------------------------ programs ------------------------------ *)

Datatype:
  form = Def string (string list) exp   (* a function *)
       | Sig string                     (* a type signature *)
       | Expr exp                       (* an expression or assignment *)
End

(* Full Shen defines functions as it reaches them. A signature changes some
   globals, as sg says. An uncaught error ends the run. *)
Definition run_full_def:
  run_full P sg E k [] s = (Val (),s) /\
  run_full P sg E k (Def f ps b::fs) s = run_full P sg ((f,(ps,b))::E) k fs s /\
  run_full P sg E k (Sig x::fs) s = run_full P sg E k fs (sg x (FST s),SND s) /\
  run_full P sg E k (Expr e::fs) s =
    case eval P T E k [] e s of
    | (Val v,s) => run_full P sg E k fs s
    | (Err e,s) => (Err e,s) | (Stuck,s) => (Stuck,s)
    | (Out,s) => (Out,s) | (Timeout,s) => (Timeout,s)
End

(* The slice has all its functions from the start, and no signatures. *)
Definition run_slice_def:
  run_slice P S' k [] s = (Val (),s) /\
  run_slice P S' k (Def f ps b::fs) s = run_slice P S' k fs s /\
  run_slice P S' k (Sig x::fs) s = run_slice P S' k fs s /\
  run_slice P S' k (Expr e::fs) s =
    case eval P F S' k [] e s of
    | (Val v,s) => run_slice P S' k fs s
    | (Err e,s) => (Err e,s) | (Stuck,s) => (Stuck,s)
    | (Out,s) => (Out,s) | (Timeout,s) => (Timeout,s)
End

Definition defs_def:
  defs [] = [] /\
  defs (Def f ps b::fs) = (f,(ps,b))::defs fs /\
  defs (Sig x::fs) = defs fs /\
  defs (Expr e::fs) = defs fs
End

(* A whole assignment makes its global safe to read from then on. *)
Definition after_def:
  after c (Set g a) = c with assigned := g INSERT c.assigned /\
  after c _ = c
End

(* The rules for a program. At each expression, rd lists the functions that
   can be reached. All are defined by then, and their bodies obey the rules. *)
Definition accept_def:
  accept c E S' [] = T /\
  accept c E S' (Def f ps b::fs) =
    (ALOOKUP E f = NONE /\ accept c ((f,(ps,b))::E) S' fs) /\
  accept c E S' (Sig x::fs) = accept c E S' fs /\
  accept c E S' (Expr e::fs) =
    ?rd. (!f n. c.ready f = SOME n ==> rd f = SOME n) /\
         sealed (c with ready := rd) E S' /\
         ok (c with ready := rd) [] e /\
         accept (after (c with ready := rd) e) E S' fs
End

val _ = export_theory();
