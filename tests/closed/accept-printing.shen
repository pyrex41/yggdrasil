\\ expect: ACCEPTED
\\ The profile replaces part of the printer, so print every kind of value a
\\ closed program can build, including a list past the printing limit.
(define upto
  0 Acc -> Acc
  N Acc -> (upto (- N 1) [N | Acc]))
(define show X -> (output "~A | ~S | ~R~%" X X X))
(show [])
(show "")
(show "plain")
(show sym)
(show true)
(show -12)
(show 2.5)
(show [1 "two" three [4 ["five"]] []])
(show [a | b])
(show [a b | "c"])
(show (upto 20 []))
(show (upto 21 []))
(show (upto 45 []))
(show [(upto 30 []) | tail-end])
(show (fail))
(show [(fail) 1])
