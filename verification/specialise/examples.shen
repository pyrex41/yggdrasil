\\ Small interpreters for ANVIL to specialise, each with a fixed program.

(anvil.allow-unfold [band poly steps repeated scaled])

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

\\ Instructions repeated an unknown number of times. A loop is left, and it
\\ prints each time round.
(define repeated
  Is N Acc -> (if (= N 0) Acc (repeated Is (- N 1) (steps Is Acc))))
(define dots
  X -> (repeated [[show 46] [add 2]] X 0))

\\ A loop with something left to do after each call.
(define scaled
  [times K] N -> (if (= N 0) 0 (+ K (scaled [times K] (- N 1)))))
(define sevens
  X -> (scaled [times 7] X))

\\ Two loops.
(define both
  X -> (+ (repeated [[add 3]] X 1) (scaled [times 5] X)))

(define main
  -> (output "~A ~A ~A ~A ~A ~A ~A ~A~%" (price-band 60) (cubic 2) (total 3) (greet 1) (by-cond 1)
             (dots 3) (sevens 6) (both 4)))
