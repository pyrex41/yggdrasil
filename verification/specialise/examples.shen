\\ Small interpreters for ANVIL to specialise, each with a fixed program.

(anvil.allow-unfold [band poly steps])

\\ A table of price bands, with an unknown price.
(define band
  [] _ -> 0
  [[over N R] | Rest] X -> (if (> X N) R (band Rest X)))
(define price-band
  X -> (band [[over 100 3] [over 50 2] [over 10 1]] X))

\\ A polynomial, given by its coefficients.
(define poly
  [] _ -> 0
  [C | Cs] X -> (+ C (* X (poly Cs X))))
(define cubic
  X -> (poly [7 0 2 1] X))

\\ Instructions, some of which write to standard output.
(define show-byte
  N -> (write-byte N (value *stoutput*)))
(define steps
  [] Acc -> Acc
  [[add N] | Rest] Acc -> (steps Rest (+ Acc N))
  [[show N] | Rest] Acc -> (do (show-byte N) (steps Rest Acc)))
(define greet
  X -> (steps [[show 72] [add 1] [show 105] [add 2]] X))

\\ These instructions need no input, so the sum is worked out beforehand.
(define total
  X -> (+ X (steps [[add 2] [add 3]] 10)))

\\ The test writes, so it has to stay though both branches are the same.
(define noisy
  X -> (do (show-byte 33) (> X 0)))
(define by-cond
  X -> 1 where (noisy X)
  X -> 1)

(define main
  -> (output "~A ~A ~A ~A ~A~%" (price-band 60) (cubic 2) (total 3) (greet 1) (by-cond 1)))
