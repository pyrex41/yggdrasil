\\ Closed application syntax for deletion-v1. The checker only inspects
\\ parsed data. It never runs forms from the supplied bundle.
(define yc.member
  _ [] -> false
  X [X | _] -> true
  X [_ | T] -> (yc.member X T))

(define yc.absent
  [H | T] Drop -> (and (yc.absent H Drop) (yc.absent T Drop))
  X Drop -> (not (yc.member X Drop)))

(define yc.subsequence
  [] [] [] -> true
  [D | Ds] [D | Rs] Drop -> (yc.subsequence Ds Rs Drop)
  [[defun F _ _] | Ds] Rs [F | Drop] -> (yc.subsequence Ds Rs Drop)
  _ _ _ -> false)

(define yc.branch
  [] _ -> true
  [[C B] | T] Fs -> (and (yc.expr C Fs)
                        (and (yc.expr B Fs) (yc.branch T Fs)))
  _ _ -> false)

(define yc.args
  [] _ -> true
  [H | T] Fs -> (and (yc.expr H Fs) (yc.args T Fs))
  _ _ -> false)

(define yc.same-size
  [] [] -> true
  [_ | Xs] [_ | Ys] -> (yc.same-size Xs Ys)
  _ _ -> false)

(define yc.user-call
  _ _ [] -> false
  F Args [[F Params] | _] -> (yc.same-size Args Params)
  F Args [_ | More] -> (yc.user-call F Args More))

(define yc.builtin
  stoutput [] -> true
  F [_] -> (yc.member F [cons? hd tl length empty? simple-error])
  F [_ _] -> (yc.member F [+ - * / = < > <= >= and or cons cn pr])
  F [_ _ _] -> (yc.member F [if shen.app])
  _ _ -> false)

(define yc.expr
  [empty? [value *macros*]] _ -> true
  [length [value *macros*]] _ -> true
  [external shen] _ -> true
  [cond | Cases] Fs -> (yc.branch Cases Fs)
  [F | Args] Fs -> (and (or (yc.user-call F Args Fs) (yc.builtin F Args))
                        (yc.args Args Fs))
  X _ -> true)

(define yc.program
  [] _ -> true
  [[defun _ _ Body] | Rest] Fs -> (and (yc.expr Body Fs) (yc.program Rest Fs))
  [Form | Rest] Fs -> (and (yc.expr Form Fs) (yc.program Rest Fs)))

(define yc.validate
  Full Reduced Drop App Fs ->
    (and (yc.program App Fs)
         (and (yc.subsequence Full Reduced Drop)
              (and (yc.absent App Drop) (yc.absent Reduced Drop)))))
