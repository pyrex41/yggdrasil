\\ Closed-profile checker (docs/closed-profile.md). It reads compiled KLambda
\\ as data and never runs it. Anything no clause recognises is a reason to
\\ refuse. The compiled image uses KLambda primitives only, so it loads
\\ without a Shen kernel.
\\
\\ A context C is [Own Prims Kernel Banned Constants Reserved]:
\\   Own          rows [Name Arity Params Body]
\\   Prims        rows [Name Arity]
\\   Kernel       rows [Name Arity Params Body], replacements already applied
\\   Banned       function names that are neither own nor an allowed primitive
\\   Constants    the globals every binary starts with
\\   Reserved     names the kernel does not let a program define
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

(define yk.own       [Own | _] -> Own)
(define yk.prims     [_ Prims | _] -> Prims)
(define yk.rows      [_ _ Kernel | _] -> Kernel)
(define yk.banned    [_ _ _ Banned | _] -> Banned)
(define yk.constants [_ _ _ _ Constants _] -> Constants)
(define yk.reserved  [_ _ _ _ _ Reserved] -> Reserved)

(define yk.row?
  F Rows -> (cons? (yk.row F Rows)))

\\ Special forms are included: some ports also bind them as functions.
(define yk.form?
  F -> (yk.member F [defun lambda let if cond and or freeze trap-error]))

(define yk.function?
  X C -> (or (yk.form? X)
             (or (yk.member X (yk.banned C))
                 (or (yk.row? X (yk.own C))
                     (or (yk.row? X (yk.prims C)) (yk.row? X (yk.rows C)))))))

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
  [value G] _ _ C Acc -> Acc where (yk.member G (yk.constants C))
  [value G] Env W _ Acc -> [[W global (if (cons? G) value G)] | Acc]
  [set G | _] _ W _ Acc -> [[W global (if (cons? G) set G)] | Acc]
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
  F _ W _ Acc -> [[W malformed F] | Acc] where (yk.form? F)
  F As W C Acc -> (yk.arity F As (yk.row F (yk.own C)) W Acc)
                  where (yk.row? F (yk.own C))
  F As W C Acc -> (yk.arity F As (yk.row F (yk.prims C)) W Acc)
                  where (yk.row? F (yk.prims C))
  F As W C Acc -> [[W call F] | (yk.arity F As (yk.row F (yk.rows C)) W Acc)]
                  where (yk.row? F (yk.rows C))
  F _ W C Acc -> [[W primitive F] | Acc] where (yk.member F (yk.banned C))
  F _ W _ Acc -> [[W unknown F] | Acc])

(define yk.arity
  F As [_ N | _] W Acc -> (if (= N (yk.size As 0)) Acc [[W arity F] | Acc]))

\\ -------------------------- kernel functions --------------------------
\\ yk.kernel Todo Seen Context -> [ok Seen], or [no Where Rule Name] for the
\\ first rule broken by a function reachable from Todo, breadth first.

(define yk.kernel
  [] Seen _ -> [ok Seen]
  [F | Fs] Seen C -> (yk.kernel Fs Seen C) where (yk.member F Seen)
  [F | Fs] Seen C -> (yk.kernel-row Fs (yk.row F (yk.rows C)) Seen C))

(define yk.kernel-row
  Fs [F _ Params Body] Seen C ->
    (let Found (yk.turn (yk.expr Body Params F C []) [])
         Bad (yk.reasons Found)
      (if (cons? Bad)
          [no | (hd Bad)]
          (yk.kernel (yk.join Fs (yk.calls Found)) [F | Seen] C))))

(define yk.reasons
  [] -> []
  [[_ call _] | T] -> (yk.reasons T)
  [R | T] -> [R | (yk.reasons T)])

(define yk.calls
  [] -> []
  [[_ call F] | T] -> [F | (yk.calls T)]
  [_ | T] -> (yk.calls T))

\\ ------------------------------ programs ------------------------------

(define yk.program
  [] _ _ Acc -> Acc
  [[defun F Params Body] | T] Seen C Acc ->
    (yk.program T [F | Seen] C
      (yk.expr Body Params F C (yk.binders Params F C (yk.fresh F Seen C Acc))))
  [[defun | _] | T] Seen C Acc -> (yk.program T Seen C [[top malformed defun] | Acc])
  [[declare F Type] | T] Seen C Acc -> (yk.program T [[declare F] | Seen] C Acc)
                                       where (yk.signature? F Type Seen C)
  [X | T] Seen C Acc ->
    (yk.program T Seen C
      (yk.early (yk.mentions X C []) [] Seen C (yk.expr X [] top C Acc))))

\\ Full Shen defines functions as it reaches them. So an expression must not
\\ lead to a function defined below it, whether or not it would be called.
\\ A function name can only occur where it is called, so mentions are calls.
(define yk.early
  [] _ _ _ Acc -> Acc
  [F | Fs] Done Seen C Acc -> (yk.early Fs Done Seen C Acc) where (yk.member F Done)
  [F | Fs] Done Seen C Acc ->
    (yk.early (yk.mentions (yk.body (yk.row F (yk.own C))) C Fs) [F | Done] Seen C Acc)
    where (yk.member F Seen)
  [F | Fs] Done Seen C Acc ->
    (yk.early Fs [F | Done] Seen C [[top called-before-definition F] | Acc]))

(define yk.body
  [_ _ _ Body] -> Body)

(define yk.mentions
  [X | Y] C Acc -> (yk.mentions X C (yk.mentions Y C Acc))
  X C Acc -> [X | Acc] where (yk.row? X (yk.own C))
  _ _ Acc -> Acc)

\\ A signature informs only the typechecker, which the binary lacks, so it
\\ can be skipped when evaluating it does nothing else. Its type must be
\\ literal data: in (declare f (string --> string)) the type is a call of a
\\ function named string. Declaring a function that already has a type, as
\\ kernel functions do, can print a warning. A dotted type fails.
(define yk.signature?
  F Type Seen C -> (and (yk.row? F (yk.own C))
                        (and (if (yk.member [declare F] Seen) false true)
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
  F Seen C Acc -> [[F redefines F] | Acc]
    where (or (or (= F true) (= F false)) (or (yk.form? F)
              (or (yk.member F Seen)
                  (or (yk.member F (yk.banned C))
                      (or (yk.member F (yk.reserved C))
                          (or (yk.row? F (yk.prims C)) (yk.row? F (yk.rows C))))))))
  _ _ _ Acc -> Acc)

\\ Replace each kernel call by the reason its callee is refused, if any, and
\\ collect the kernel functions an accepted program needs.
(define yk.resolve
  [] _ Seen Out -> [(yk.turn Out []) Seen]
  [[W call F] | T] C Seen Out -> (yk.resolved W F (yk.kernel [F] Seen C) T C Seen Out)
  [R | T] C Seen Out -> (yk.resolve T C Seen (yk.add R Out)))

(define yk.resolved
  _ _ [ok Seen] T C _ Out -> (yk.resolve T C Seen Out)
  W F [no G Rule Name] T C Seen Out ->
    (yk.resolve T C Seen (yk.add [W kernel F G Rule Name] Out)))

(define yk.add
  R Out -> (if (yk.member R Out) Out [R | Out]))

\\ -> [Reasons KernelFunctions]. Accepted exactly when Reasons is empty.
(define yk.check
  Forms C -> (yk.resolve (yk.turn (yk.program Forms [] C []) []) C [] []))
