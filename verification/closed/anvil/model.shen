\\ The closed profile: KLambda, how it runs, and the rules.
\\ The same model as ../closedModelScript.sml. The differences are in README.md.

(hol.init-data)

\\ ------------------------------ KLambda ------------------------------

\\ `and`, `or` and `cond` are written with ifte. call names its function.
\\ thaw is the one application to no argument. match-fail is the kernel's
\\ call of shen.f-error with the name of the function that failed.
(hol.datatype [] [[lit [lnum string] [lstr string] [lbool bool] [lnil] [lsym string]]])

(hol.datatype []
  [[exp [quote lit]
        [local string]
        [prim string exps]
        [call string exps]
        [appl exp exp]
        [thaw exp]
        [ifte exp exp exp]
        [bind string exp exp]
        [lambda string exp]
        [freeze exp]
        [trap exp exp]
        [set string exp]
        [global string]
        [match-fail string]]
   [exps [no-exps] [exps-cons exp exps]]])

\\ opaque stands for anything a port keeps to itself, such as a stream.
(hol.datatype []
  [[val [atom lit]
        [kcons val val]
        [exn string]
        [opaque nat]
        [clo env string exp]
        [frz env exp]]
   [env [empty-env] [with string val env]]])

\\ stuck: the code is missing something it needs. No program can catch it.
\\ out: the run did something the guarantee excludes.
\\ timeout: the bound on nested calls was reached.
(hol.datatype ['a] [[res [ok 'a] [err val] [stuck] [out] [timeout]]])
(hol.datatype [] [[act [run-code env exp] [ret val] [bad]]])

(hol.define lens.eqs
  [[= [lens no-exps] 0]
   [= [lens [exps-cons e es]] [suc [lens es]]]])

(hol.define lookup.eqs
  [[= [lookup x empty-env] none]
   [= [lookup x [with y v env]] [if [= x y] [some v] [lookup x env]]]])

(hol.define dom.eqs
  [[= [dom empty-env] nil]
   [= [dom [with y v env]] [cons y [dom env]]]])

(hol.define curry.eqs
  [[= [curry nil b] b]
   [= [curry [cons p ps] b] [lambda p [curry ps b]]]])

(hol.define zip-first.eqs
  [[= [zip-first p rest nil] empty-env]
   [= [zip-first p rest [cons v vs]] [with p v [rest vs]]]])
(hol.define zip.eqs
  [[= [zip nil vs] empty-env]
   [= [zip [cons p ps] vs] [zip-first p [zip ps] vs]]])

\\ --- How a step goes on ---
\\ A computation is a result and a state. A state is the globals and the
\\ outside world. The world is any type: it holds the input still to be read
\\ and the output written.

(hol.define go.eqs
  [[= [go [ok v] s f] [f v s]]
   [= [go [err e] s f] [pair [err e] s]]
   [= [go stuck s f] [pair stuck s]]
   [= [go out s f] [pair out s]]
   [= [go timeout s f] [pair timeout s]]])
(hol.define then.eqs [[= [then [pair r s] f] [go r s f]]])

(hol.define rescue.eqs
  [[= [rescue [ok v] s f] [pair [ok v] s]]
   [= [rescue [err e] s f] [f e s]]
   [= [rescue stuck s f] [pair stuck s]]
   [= [rescue out s f] [pair out s]]
   [= [rescue timeout s f] [pair timeout s]]])
(hol.define catch.eqs [[= [catch [pair r s] f] [rescue r s f]]])

(hol.define found.eqs
  [[= [found none] stuck]
   [= [found [some v]] [ok v]]])

(hol.define update [[= [update t g v] [lam h [if [= h g] [some v] [t h]]]]])

\\ --- Applying values ---
\\ fns gives the parameters and body of each function there is. Applying a
\\ symbol looks up the function it names, as full Shen does.

(hol.define act-rest.eqs
  [[= [act-rest nil p b v] [run-code [with p v empty-env] b]]
   [= [act-rest [cons q ps] p b v] [ret [clo [with p v empty-env] q [curry ps b]]]]])
(hol.define act-params.eqs
  [[= [act-params nil b v] bad]
   [= [act-params [cons p ps] b v] [act-rest ps p b v]]])
(hol.define act-fn.eqs
  [[= [act-fn none v] bad]
   [= [act-fn [some d] v] [act-params [fst d] [snd d] v]]])
(hol.define act-lit.eqs
  [[= [act-lit [lsym f] fns v] [act-fn [fns f] v]]
   [= [act-lit [lnum n] fns v] bad]
   [= [act-lit [lstr n] fns v] bad]
   [= [act-lit [lbool b] fns v] bad]
   [= [act-lit lnil fns v] bad]])
(hol.define act-on.eqs
  [[= [act-on fns [clo env x b] v] [run-code [with x v env] b]]
   [= [act-on fns [atom l] v] [act-lit l fns v]]
   [= [act-on fns [kcons a b] v] bad]
   [= [act-on fns [exn m] v] bad]
   [= [act-on fns [opaque n] v] bad]
   [= [act-on fns [frz env b] v] bad]])

\\ deeper runs code one call further down.
(hol.define perform.eqs
  [[= [perform deeper [run-code env b] s] [deeper env b s]]
   [= [perform deeper [ret u] s] [pair [ok u] s]]
   [= [perform deeper bad s] [pair [err [exn "apply"]] s]]])

(hol.define enter.eqs
  [[= [enter deeper none vs s] [pair stuck s]]
   [= [enter deeper [some d] vs s]
      [if [= [len [fst d]] [len vs]]
          [deeper [zip [fst d] vs] [snd d] s]
          [pair stuck s]]]])

(hol.define open-frozen.eqs
  [[= [open-frozen deeper [frz env b] s] [deeper env b s]]
   [= [open-frozen deeper [atom l] s] [pair [err [exn "thaw"]] s]]
   [= [open-frozen deeper [kcons a b] s] [pair [err [exn "thaw"]] s]]
   [= [open-frozen deeper [exn m] s] [pair [err [exn "thaw"]] s]]
   [= [open-frozen deeper [opaque n] s] [pair [err [exn "thaw"]] s]]
   [= [open-frozen deeper [clo env x b] s] [pair [err [exn "thaw"]] s]]])

(hol.define branch-lit.eqs
  [[= [branch-lit [lbool b] f g s] [if b [f s] [g s]]]
   [= [branch-lit [lnum n] f g s] [pair [err [exn "if"]] s]]
   [= [branch-lit [lstr n] f g s] [pair [err [exn "if"]] s]]
   [= [branch-lit [lsym n] f g s] [pair [err [exn "if"]] s]]
   [= [branch-lit lnil f g s] [pair [err [exn "if"]] s]]])
(hol.define branch.eqs
  [[= [branch [atom l] f g s] [branch-lit l f g s]]
   [= [branch [kcons a b] f g s] [pair [err [exn "if"]] s]]
   [= [branch [exn m] f g s] [pair [err [exn "if"]] s]]
   [= [branch [opaque n] f g s] [pair [err [exn "if"]] s]]
   [= [branch [clo env x b] f g s] [pair [err [exn "if"]] s]]
   [= [branch [frz env b] f g s] [pair [err [exn "if"]] s]]])

\\ --- Evaluation ---
\\ port gives the primitives. In the full kernel a failed match inside the
\\ kernel prompts the user, which the guarantee excludes.

(hol.define ev.eqs
  [[= [ev port full fns deeper [quote l] env s] [pair [ok [atom l]] s]]
   [= [ev port full fns deeper [local x] env s] [pair [found [lookup x env]] s]]
   [= [ev port full fns deeper [prim p es] env s]
      [then [evs port full fns deeper es env s]
        [lam vs s1 [pair [fst [port p vs [snd s1]]]
                         [pair [fst s1] [snd [port p vs [snd s1]]]]]]]]
   [= [ev port full fns deeper [call f es] env s]
      [then [evs port full fns deeper es env s] [enter deeper [fns f]]]]
   [= [ev port full fns deeper [appl a b] env s]
      [then [ev port full fns deeper a env s]
        [lam f s1 [then [ev port full fns deeper b env s1]
          [lam v [perform deeper [act-on fns f v]]]]]]]
   [= [ev port full fns deeper [thaw a] env s]
      [then [ev port full fns deeper a env s] [open-frozen deeper]]]
   [= [ev port full fns deeper [ifte a b d] env s]
      [then [ev port full fns deeper a env s]
        [lam v [branch v [ev port full fns deeper b env] [ev port full fns deeper d env]]]]]
   [= [ev port full fns deeper [bind x a b] env s]
      [then [ev port full fns deeper a env s]
        [lam v [ev port full fns deeper b [with x v env]]]]]
   [= [ev port full fns deeper [lambda x b] env s] [pair [ok [clo env x b]] s]]
   [= [ev port full fns deeper [freeze b] env s] [pair [ok [frz env b]] s]]
   [= [ev port full fns deeper [trap a h] env s]
      [catch [ev port full fns deeper a env s]
        [lam e s1 [then [ev port full fns deeper h env s1]
          [lam f [perform deeper [act-on fns f e]]]]]]]
   [= [ev port full fns deeper [set g a] env s]
      [then [ev port full fns deeper a env s]
        [lam v s1 [pair [ok v] [pair [update [fst s1] g v] [snd s1]]]]]]
   [= [ev port full fns deeper [global g] env s] [pair [found [fst s g]] s]]
   [= [ev port full fns deeper [match-fail f] env s]
      [pair [if full out [err [exn f]]] s]]
   [= [evs port full fns deeper no-exps env s] [pair [ok nil] s]]
   [= [evs port full fns deeper [exps-cons e es] env s]
      [then [ev port full fns deeper e env s]
        [lam v s1 [then [evs port full fns deeper es env s1]
          [lam vs s2 [pair [ok [cons v vs]] s2]]]]]]])

\\ k bounds the nested calls.
(hol.define eval.eqs
  [[= [eval port full fns 0]
      [ev port full fns [lam env e s [pair timeout s]]]]
   [= [eval port full fns [suc k]]
      [ev port full fns [lam env e [eval port full fns k e env]]]]])

\\ ------------------------------ the rules ------------------------------

\\ names     every function name in the full system
\\ prims     the allowed primitives, with their number of arguments
\\ writes    globals the program assigns
\\ shared    those and the constants every program starts with
\\ ready     functions that can be reached, with their number of arguments
\\ assigned  globals that surely have a value
(hol.datatype []
  [[ctxt [context [string -> bool] [string -> [opt nat]] [string -> bool]
                  [string -> bool] [string -> [opt nat]] [string -> bool]]]])
(hol.define names.eqs [[= [names [context n p w sh rd asg]] n]])
(hol.define prims.eqs [[= [prims [context n p w sh rd asg]] p]])
(hol.define writes.eqs [[= [writes [context n p w sh rd asg]] w]])
(hol.define shared.eqs [[= [shared [context n p w sh rd asg]] sh]])
(hol.define ready.eqs [[= [ready [context n p w sh rd asg]] rd]])
(hol.define assigned.eqs [[= [assigned [context n p w sh rd asg]] asg]])
(hol.define with-ready.eqs
  [[= [with-ready [context n p w sh rd asg] r] [context n p w sh r asg]]])
(hol.define with-assigned.eqs
  [[= [with-assigned [context n p w sh rd asg] a] [context n p w sh rd a]]])

(hol.define lit-ok.eqs
  [[= [lit-ok c [lsym f]] [~ [names c f]]]
   [= [lit-ok c [lnum n]] true]
   [= [lit-ok c [lstr n]] true]
   [= [lit-ok c [lbool b]] true]
   [= [lit-ok c lnil] true]])

\\ scope lists the local variables.
(hol.define fine.eqs
  [[= [fine c [quote l] scope] [lit-ok c l]]
   [= [fine c [local x] scope] [mem x scope]]
   [= [fine c [prim p es] scope] [and [= [prims c p] [some [lens es]]] [fines c es scope]]]
   [= [fine c [call f es] scope] [and [= [ready c f] [some [lens es]]] [fines c es scope]]]
   [= [fine c [appl a b] scope] [and [fine c a scope] [fine c b scope]]]
   [= [fine c [thaw a] scope] [fine c a scope]]
   [= [fine c [ifte a b d] scope] [and [fine c a scope] [fine c b scope] [fine c d scope]]]
   [= [fine c [bind x a b] scope] [and [fine c a scope] [fine c b [cons x scope]]]]
   [= [fine c [lambda x b] scope] [fine c b [cons x scope]]]
   [= [fine c [freeze b] scope] [fine c b scope]]
   [= [fine c [trap a h] scope] [and [fine c a scope] [fine c h scope]]]
   [= [fine c [set g a] scope] [and [writes c g] [fine c a scope]]]
   [= [fine c [global g] scope] [assigned c g]]
   [= [fine c [match-fail f] scope] true]
   [= [fines c no-exps scope] true]
   [= [fines c [exps-cons e es] scope] [and [fine c e scope] [fines c es scope]]]])

\\ A clean value holds no name of a function.
(hol.define clean.eqs
  [[= [clean c [atom l]] [lit-ok c l]]
   [= [clean c [kcons a b]] [and [clean c a] [clean c b]]]
   [= [clean c [exn m]] true]
   [= [clean c [opaque n]] true]
   [= [clean c [clo env x b]] [and [fine c b [cons x [dom env]]] [cleans c env]]]
   [= [clean c [frz env b]] [and [fine c b [dom env]] [cleans c env]]]
   [= [cleans c empty-env] true]
   [= [cleans c [with x v env]] [and [clean c v] [cleans c env]]]])

\\ The replaced kernel functions. The first body is the kernel's and the second
\\ is the slice's.
(hol.inductive [[scope [list string]]] [[swap [exp -> exp -> bool]]]
  [[swap e e]
   [==> [swap a a2] [swap b b2] [swap d d2] [swap [ifte a b d] [ifte a2 b2 d2]]]
   [==> [mem x scope] [swap b b2]
        [swap [ifte [prim "absvector?" [exps-cons [local x] no-exps]] a b] b2]]
   [==> [mem x scope]
        [swap [trap [prim "str" [exps-cons [local x] no-exps]] h]
              [prim "str" [exps-cons [local x] no-exps]]]]])

\\ Every function that can be reached is present in both systems, and its body
\\ obeys the rules.
(hol.define sealed
  [[= [sealed c full slice]
      [and [! f [==> [~ [= [full f] none]] [names c f]]]
           [! f [==> [~ [= [slice f] none]] [names c f]]]
           [! f n [==> [= [ready c f] [some n]]
             [? ps b b2 [and [= [full f] [some [pair ps b]]]
                             [= [slice f] [some [pair ps b2]]]
                             [= [len ps] n]
                             [swap ps b b2]
                             [fine c b2 ps]]]]]]]])

(hol.define agree
  [[= [agree c t t2]
      [and [! g [==> [shared c g] [= [t g] [t2 g]]]]
           [! g v [==> [shared c g] [= [t g] [some v]] [clean c v]]]
           [! g [==> [assigned c g] [and [shared c g] [~ [= [t g] none]]]]]]]])

\\ A result that the slice may give.
(hol.define good.eqs
  [[= [good c q [ok v]] [q v]]
   [= [good c q [err e]] [clean c e]]
   [= [good c q stuck] false]
   [= [good c q out] true]
   [= [good c q timeout] true]])

\\ What is assumed of the port. It holds for any choice of reachable functions
\\ and assigned globals, since a primitive cannot depend on that.
(hol.define port-ok-at
  [[= [port-ok-at d port]
      [and [! p vs w [==> [= [prims d p] [some [len vs]]] [all [clean d] vs]
                          [good d [clean d] [fst [port p vs w]]]]]
           [! v w [==> [clean d v]
                       [= [port "absvector?" [cons v nil] w] [pair [ok [atom [lbool false]]] w]]]]
           [! v w e [==> [clean d v] [~ [= [fst [port "str" [cons v nil] w]] [err e]]]]]]]])
(hol.define port-ok
  [[= [port-ok c port] [! rd asg [port-ok-at [with-assigned [with-ready c rd] asg] port]]]])

\\ ------------------------------ programs ------------------------------

\\ def is a function, sig a type signature and run an expression or assignment.
(hol.datatype [] [[form [def string [list string] exp] [sig string] [run exp]]])
(hol.datatype [] [[unit [done]]])

\\ Full Shen defines functions as it reaches them. A signature changes some
\\ globals, as sg says. An uncaught error ends the run.
(hol.define full-form.eqs
  [[= [full-form port sg k [def f ps b] more defs s] [more [cons [pair f [pair ps b]] defs] s]]
   [= [full-form port sg k [sig x] more defs s] [more defs [pair [sg x [fst s]] [snd s]]]]
   [= [full-form port sg k [run e] more defs s]
      [then [eval port true [look defs] k e empty-env s] [lam v [more defs]]]]])
(hol.define run-full.eqs
  [[= [run-full port sg k nil defs s] [pair [ok done] s]]
   [= [run-full port sg k [cons x xs] defs s]
      [full-form port sg k x [run-full port sg k xs] defs s]]])

\\ The slice has all its functions from the start, and no signatures.
(hol.define slice-form.eqs
  [[= [slice-form port defs k [def f ps b] more s] [more s]]
   [= [slice-form port defs k [sig x] more s] [more s]]
   [= [slice-form port defs k [run e] more s]
      [then [eval port false [look defs] k e empty-env s] [lam v more]]]])
(hol.define run-slice.eqs
  [[= [run-slice port defs k nil s] [pair [ok done] s]]
   [= [run-slice port defs k [cons x xs] s]
      [slice-form port defs k x [run-slice port defs k xs] s]]])

(hol.define defs-form.eqs
  [[= [defs-form [def f ps b] rest] [cons [pair f [pair ps b]] rest]]
   [= [defs-form [sig x] rest] rest]
   [= [defs-form [run e] rest] rest]])
(hol.define defs-of.eqs
  [[= [defs-of nil] nil]
   [= [defs-of [cons x xs]] [defs-form x [defs-of xs]]]])

\\ A whole assignment makes its global safe to read from then on.
(hol.define writes-now.eqs
  (map (/. E [= [writes-now E g] (if (= (hd E) set) [= g h] false)])
       [[set h a] [quote l] [local x] [prim p es] [call f es] [appl a b] [thaw a]
        [ifte a b d] [bind x a b] [lambda x b] [freeze b] [trap a b] [global h]
        [match-fail f]]))
(hol.define after
  [[= [after c e] [with-assigned c [lam g [or [writes-now e g] [assigned c g]]]]]])

\\ The rules for a program. At each expression, rd lists the functions that can
\\ be reached. All are defined by then, and their bodies obey the rules.
(hol.define accept-form.eqs
  [[= [accept-form slice [def f ps b] more c defs]
      [and [= [look defs f] none] [more c [cons [pair f [pair ps b]] defs]]]]
   [= [accept-form slice [sig x] more c defs] [more c defs]]
   [= [accept-form slice [run e] more c defs]
      [? rd [and [! f n [==> [= [ready c f] [some n]] [= [rd f] [some n]]]]
                 [sealed [with-ready c rd] [look defs] [look slice]]
                 [fine [with-ready c rd] e nil]
                 [more [after [with-ready c rd] e] defs]]]]])
(hol.define accept.eqs
  [[= [accept slice nil c defs] true]
   [= [accept slice [cons x xs] c defs] [accept-form slice x [accept slice xs] c defs]]])
