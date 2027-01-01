\\ Closed-profile checker (docs/closed-profile.md). It reads compiled KLambda
\\ as data and never runs it. Anything no clause recognises is a reason to
\\ refuse. The compiled image uses KLambda primitives and `hash` only, so it
\\ loads without a Shen kernel.
\\
\\ The caller supplies [Own Prims Kernel Banned Constants Reserved Taken]:
\\   Own          rows [Name Arity Params Body]
\\   Prims        rows [Name Arity]
\\   Kernel       rows [Name Arity Params Body], replacements already applied
\\   Banned       function names that are neither own nor an allowed primitive
\\   Constants    the globals every binary starts with
\\   Reserved     names the kernel does not let a program define
\\   Taken        every global the kernel or a port uses, Constants included
\\ A context C is [Names Globals]. Names is a table of rows
\\ [Name Kind Arity Params Body Shadowed]. Kind is own, prim, kernel, banned,
\\ form or reserved. Globals is a table of rows [Name Kind]. Kind is constant,
\\ taken, or own for a global the program assigns.
\\ A reason is [Where Rule Name]. The rule `call` is not a reason: it records
\\ a call to a kernel function, which yk.kernel then checks by the same rules.

(define yk.member
  _ [] -> false
  X [X | _] -> true
  X [_ | T] -> (yk.member X T))

(define yk.row
  _ [] -> []
  F [[F | R] | _] -> [F | R]
  F [_ | T] -> (yk.row F T))

(define yk.join
  [] Ys -> Ys
  [X | Xs] Ys -> [X | (yk.join Xs Ys)])

(define yk.turn
  [] Ys -> Ys
  [X | Xs] Ys -> (yk.turn Xs [X | Ys]))

(define yk.size
  [] N -> N
  [_ | T] N -> (yk.size T (+ N 1)))

\\ ------------------------------- tables -------------------------------
\\ A table is a vector of buckets of rows, each headed by its name. A name is
\\ found by comparing names, so `hash` affects speed and not the answer.
\\ yk.put changes the table it is given and returns it. No caller uses a table
\\ as it was before a yk.put, so these behave as finite maps.

(define yk.width -> 4096)

(define yk.table
  -> (yk.clear (absvector (yk.width)) 0))

(define yk.clear
  V N -> V where (= N (yk.width))
  V N -> (yk.clear (address-> V N []) (+ N 1)))

(define yk.get
  F V -> (if (cons? F) [] (yk.row F (<-address V (hash F (yk.width))))))

(define yk.put
  [F | R] V -> (let N (hash F (yk.width))
                 (address-> V N [[F | R] | (<-address V N)])))

(define yk.in?
  F V -> (cons? (yk.get F V)))

(define yk.names   [Names _] -> Names)
(define yk.globals [_ Globals] -> Globals)

\\ The first row entered for a name stands, so forms come first. Some ports
\\ also bind those as functions.
(define yk.enter
  Kind [] V -> V
  Kind [[F | R] | T] V -> (yk.enter Kind T (if (yk.in? F V) V (yk.put [F Kind | R] V)))
  Kind [F | T] V -> (yk.enter Kind [[F] | T] V))

\\ A program's own row hides any other but a form, and records that it did.
(define yk.enter-own
  [] V -> V
  [[F N Params Body] | T] V ->
    (yk.enter-own T (yk.own-row (yk.kind (yk.get F V)) F N Params Body V)))

(define yk.own-row
  form _ _ _ _ V -> V
  own _ _ _ _ V -> V
  Kind F N Params Body V -> (yk.put [F own N Params Body Kind] V))

(define yk.kind
  [_ Kind | _] -> Kind
  _ -> none)

(define yk.context
  [Own Prims Kernel Banned Constants Reserved Taken] Forms ->
    [(yk.enter-own Own
       (yk.enter reserved Reserved
         (yk.enter banned Banned
           (yk.enter kernel Kernel
             (yk.enter prim Prims
               (yk.enter form [defun lambda let if cond and or freeze trap-error]
                 (yk.table)))))))
     (yk.enter own (yk.assigned Forms)
       (yk.enter taken Taken
         (yk.enter constant Constants (yk.table))))])

\\ The names of top-level assignments.
(define yk.assigned
  [] -> []
  [[set G _] | T] -> [G | (yk.assigned T)] where (if (cons? G) false true)
  [_ | T] -> (yk.assigned T))

(define yk.find
  F C -> (yk.get F (yk.names C)))

(define yk.own?
  F C -> (= own (yk.kind (yk.find F C))))

\\ A program's own global has a name that is not a function's, since it would
\\ otherwise be unclear in yk.mentions, and not one a port may use.
(define yk.own-global?
  G C -> (and (= own (yk.kind (yk.get G (yk.globals C))))
              (if (yk.function? G C) false (yk.plain? G))))

(define yk.plain?
  G -> false where (or (number? G) (or (string? G) (= G [])))
  G -> false where (or (= G true) (= G false))
  G -> (if (yk.starts? "shen" (str G)) false true))

(define yk.starts?
  "" _ -> true
  _ "" -> false
  A B -> (if (= (pos A 0) (pos B 0)) (yk.starts? (tlstr A) (tlstr B)) false))

\\ Why a global is refused: nothing but its missing assignment, or its name.
(define yk.global-rule
  G Env C -> global where (or (cons? G) (yk.member G Env))
  G _ C -> (if (and (= none (yk.kind (yk.get G (yk.globals C))))
                    (if (yk.function? G C) false (yk.plain? G)))
               not-assigned-at-top
               global))

(define yk.writable?
  G Env C -> (and (if (or (cons? G) (yk.member G Env)) false true)
                  (yk.own-global? G C)))

\\ A local variable can share a global's name. Then the name is computed.
(define yk.readable?
  G Env C -> (and (if (or (cons? G) (yk.member G Env)) false true)
                  (or (= constant (yk.kind (yk.get G (yk.globals C))))
                      (yk.own-global? G C))))

(define yk.function?
  X C -> (yk.callable? (yk.kind (yk.find X C))))

(define yk.callable?
  none -> false
  reserved -> false
  _ -> true)

\\ ---------------------------- expressions ----------------------------
\\ yk.expr Expression Locals Where Context Reasons -> Reasons, newest first.

(define yk.expr
  [F | As] Env W C Acc -> (yk.value-call F As Env W C Acc)
                          where (or (cons? F) (yk.member F Env))
  [lambda X B] Env W C Acc -> (yk.expr B [X | Env] W C (yk.binder X W C Acc))
  [let X A B] Env W C Acc ->
    (yk.expr B [X | Env] W C (yk.expr A Env W C (yk.binder X W C Acc)))
  [cond | Cases] Env W C Acc -> (yk.cases Cases Env W C Acc)
  [if A B D] Env W C Acc -> (yk.args [A B D] Env W C Acc)
  [and A B] Env W C Acc -> (yk.args [A B] Env W C Acc)
  [or A B] Env W C Acc -> (yk.args [A B] Env W C Acc)
  [trap-error A B] Env W C Acc -> (yk.args [A B] Env W C Acc)
  [freeze A] Env W C Acc -> (yk.expr A Env W C Acc)
  \\ A failure handler is told which function failed, by name. The profile's
  \\ handler only prints that name, so it is not a function used as a value.
  [shen.f-error F] _ W _ Acc -> [[W call shen.f-error] | Acc]
                                where (if (cons? F) false true)
  \\ The compiler expands (fn F), and a call of F, when it knows F. What it
  \\ leaves as (fn F) is a function that nothing defines.
  [fn F] Env W C Acc -> [[W unknown F] | Acc]
                        where (if (or (cons? F) (yk.member F Env)) false
                                  (if (yk.function? F C) false true))
  [value G] Env _ C Acc -> Acc where (yk.readable? G Env C)
  [value G] Env W C Acc -> [[W (yk.global-rule G Env C) (if (cons? G) value G)] | Acc]
  [set G X] Env W C Acc -> (yk.expr X Env W C Acc) where (yk.writable? G Env C)
  [set G | _] Env W C Acc -> [[W (yk.global-rule G Env C) (if (cons? G) set G)] | Acc]
  [F | As] Env W C Acc -> (yk.args As Env W C (yk.named F As W C Acc))
  X Env _ _ Acc -> Acc where (yk.member X Env)
  X _ W C Acc -> [[W name-as-value X] | Acc] where (yk.function? X C)
  _ _ _ _ Acc -> Acc)

\\ The result of any expression may be applied to one argument. No symbol
\\ that names a function can be that result, so it is a closure or an error.
(define yk.value-call
  \\ (defun thaw (F) (F)) is the one place a value is applied to nothing.
  F [] Env thaw C Acc -> (yk.head F Env thaw C Acc)
  F [A] Env W C Acc -> (yk.expr A Env W C (yk.head F Env W C Acc))
  F As Env W C Acc -> (yk.args As Env W C
                        (yk.head F Env W C [[W malformed value-call] | Acc])))

(define yk.head
  F Env W C Acc -> (if (cons? F) (yk.expr F Env W C Acc) Acc))

(define yk.binder
  X W C Acc -> [[W malformed binder] | Acc]
               where (or (cons? X) (or (number? X) (or (string? X) (= X []))))
  X W C Acc -> [[W malformed X] | Acc] where (yk.function? X C)
  _ _ _ Acc -> Acc)

(define yk.args
  [] _ _ _ Acc -> Acc
  [A | As] Env W C Acc -> (yk.args As Env W C (yk.expr A Env W C Acc))
  _ _ W _ Acc -> [[W malformed arguments] | Acc])

(define yk.cases
  [] _ _ _ Acc -> Acc
  [[A B] | More] Env W C Acc -> (yk.cases More Env W C (yk.args [A B] Env W C Acc))
  _ _ W _ Acc -> [[W malformed cond] | Acc])

(define yk.named
  F _ W _ Acc -> [[W malformed application] | Acc]
                 where (or (number? F) (or (string? F) (= F [])))
  F As W C Acc -> (yk.apply F As (yk.find F C) W Acc))

(define yk.apply
  F As [_ own | R] W Acc -> (yk.arity F As R W Acc)
  F As [_ prim | R] W Acc -> (yk.arity F As R W Acc)
  F As [_ kernel | R] W Acc -> [[W call F] | (yk.arity F As R W Acc)]
  F _ [_ form | _] W Acc -> [[W malformed F] | Acc]
  F _ [_ banned | _] W Acc -> [[W primitive F] | Acc]
  F _ _ W Acc -> [[W unknown F] | Acc])

(define yk.arity
  F As [N | _] W Acc -> (if (= N (yk.size As 0)) Acc [[W arity F] | Acc]))

\\ -------------------------- kernel functions --------------------------
\\ yk.kernel Todo Seen Good Context -> [ok Seen], or [no Where Rule Name] for
\\ the first rule broken by a function reachable from Todo, breadth first.
\\ Seen lists the functions visited. Good is a table of those already accepted
\\ together with everything they reach.

(define yk.kernel
  [] Seen _ _ -> [ok Seen]
  [F | Fs] Seen Good C -> (yk.kernel Fs Seen Good C)
                          where (or (yk.member F Seen) (yk.in? F Good))
  [F | Fs] Seen Good C -> (yk.kernel-row Fs (yk.find F C) Seen Good C))

(define yk.kernel-row
  Fs [F _ _ Params Body] Seen Good C ->
    (let Found (yk.turn (yk.expr Body Params F C []) [])
         Bad (yk.reasons Found)
      (if (cons? Bad)
          [no | (hd Bad)]
          (yk.kernel (yk.join Fs (yk.calls Found)) [F | Seen] Good C))))

(define yk.reasons
  [] -> []
  [[_ call _] | T] -> (yk.reasons T)
  [R | T] -> [R | (yk.reasons T)])

(define yk.calls
  [] -> []
  [[_ call F] | T] -> [F | (yk.calls T)]
  [_ | T] -> (yk.calls T))

\\ ------------------------------ programs ------------------------------

\\ yk.program Forms Seen Typed Done Context Reasons -> Reasons. The tables
\\ hold the functions defined and globals assigned so far, the functions with
\\ a signature, and those yk.early has visited.
(define yk.program
  [] _ _ _ _ Acc -> Acc
  [[defun F Params Body] | T] Seen Typed Done C Acc ->
    (let Fresh (yk.fresh F Seen C Acc)
      (yk.program T (if (cons? F) Seen (yk.put [F] Seen)) Typed Done C
        (yk.expr Body Params F C (yk.binders Params F C Fresh))))
  [[defun | _] | T] Seen Typed Done C Acc ->
    (yk.program T Seen Typed Done C [[top malformed defun] | Acc])
  [[declare F Type] | T] Seen Typed Done C Acc ->
    (yk.program T Seen (yk.put [F] Typed) Done C Acc)
    where (yk.signature? F Type Typed C)
  \\ A program's own globals are those it assigns here, as a whole form. Only
  \\ such an assignment makes a name safe to read, after its expression runs.
  \\ Assignments elsewhere may or may not happen.
  [[set G X] | T] Seen Typed Done C Acc ->
    (let Found (yk.top X Seen Done C Acc)
      (yk.program T (yk.put [G] Seen) Typed Done C Found))
    where (yk.writable? G [] C)
  [X | T] Seen Typed Done C Acc ->
    (yk.program T Seen Typed Done C (yk.top X Seen Done C Acc)))

(define yk.top
  X Seen Done C Acc ->
    (yk.early (yk.mentions X C []) Seen Done C (yk.expr X [] top C Acc)))

\\ Full Shen defines functions as it reaches them. So an expression must not
\\ lead to a function defined below it, whether or not it would be called.
\\ A function name can only occur where it is called, so mentions are calls.
\\ Nor may it lead to a read of a global assigned below it.
\\ A function visited for one expression need not be visited for the next:
\\ whatever it reaches was defined by then, or has been reported.
(define yk.early
  [] _ _ _ Acc -> Acc
  [F | Fs] Seen Done C Acc -> (yk.early Fs Seen Done C Acc) where (yk.in? F Done)
  [F | Fs] Seen Done C Acc ->
    (yk.early (yk.mentions (yk.body (yk.find F C)) C Fs) Seen (yk.put [F] Done) C Acc)
    where (yk.in? F Seen)
  [F | Fs] Seen Done C Acc ->
    (yk.early Fs Seen Done C [[top (yk.early-rule F C) F] | Acc]))

(define yk.early-rule
  F C -> (if (yk.own? F C) called-before-definition read-before-assignment))

\\ A global has no body.
(define yk.body
  [_ _ _ _ Body | _] -> Body
  _ -> [])

(define yk.mentions
  [value G] C Acc -> [G | Acc] where (and (if (cons? G) false true) (yk.own-global? G C))
  [X | Y] C Acc -> (yk.mentions X C (yk.mentions Y C Acc))
  X C Acc -> [X | Acc] where (yk.own? X C)
  _ _ Acc -> Acc)

\\ A signature informs only the typechecker, which the binary lacks, so it
\\ can be skipped when evaluating it does nothing else. Its type must be
\\ literal data: in (declare f (string --> string)) the type is a call of a
\\ function named string. Declaring a function that already has a type, as
\\ kernel functions do, can print a warning. A dotted type fails.
(define yk.signature?
  F Type Typed C -> (and (yk.own? F C)
                         (and (if (yk.in? F Typed) false true)
                              (yk.literal? Type))))

(define yk.literal?
  [cons A []] -> (yk.literal? A)
  [cons A [cons | B]] -> (and (yk.literal? A) (yk.literal? [cons | B]))
  [_ | _] -> false
  _ -> true)

(define yk.binders
  [] _ _ Acc -> Acc
  [X | Xs] W C Acc -> (yk.binders Xs W C (yk.binder X W C Acc))
  _ W _ Acc -> [[W malformed parameters] | Acc])

(define yk.fresh
  F Seen C Acc -> Acc where (and (yk.new? (yk.find F C))
                                 (if (yk.in? F Seen) false true))
  F _ _ Acc -> [[F redefines F] | Acc])

(define yk.new?
  [_ own _ _ _ none] -> true
  _ -> false)

\\ Replace each kernel call by the reason its callee is refused, if any, and
\\ collect the kernel functions an accepted program needs. Good and Bad are
\\ tables of the callees already decided. Reasons may repeat.
(define yk.resolve
  [] _ _ _ Needs Out -> [(yk.turn Out []) Needs]
  [[W call F] | T] C Good Bad Needs Out ->
    (yk.resolve T C Good Bad Needs Out) where (yk.in? F Good)
  [[W call F] | T] C Good Bad Needs Out ->
    (yk.resolve T C Good Bad Needs [[W kernel | (yk.get F Bad)] | Out])
    where (yk.in? F Bad)
  [[W call F] | T] C Good Bad Needs Out ->
    (yk.resolved W F (yk.kernel [F] [] Good C) T C Good Bad Needs Out)
  [R | T] C Good Bad Needs Out -> (yk.resolve T C Good Bad Needs [R | Out]))

(define yk.resolved
  _ _ [ok Seen] T C Good Bad Needs Out ->
    (yk.resolve T C (yk.accept Seen Good) Bad (yk.turn Seen Needs) Out)
  W F [no | Reason] T C Good Bad Needs Out ->
    (yk.resolve T C Good (yk.put [F | Reason] Bad) Needs [[W kernel F | Reason] | Out]))

(define yk.accept
  [] Good -> Good
  [F | Fs] Good -> (yk.accept Fs (yk.put [F] Good)))

\\ -> [Reasons KernelFunctions]. Accepted exactly when Reasons is empty.
(define yk.check
  Forms Given ->
    (let C (yk.context Given Forms)
      (yk.resolve
        (yk.turn (yk.program Forms (yk.table) (yk.table) (yk.table) C []) [])
        C (yk.table) (yk.table) [] [])))
