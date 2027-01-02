\\ expect: ACCEPTED
(set *n* 0)
(set *log* [])
(set *memo* [])

(define tick
  -> (set *n* (+ 1 (value *n*))))

(define note
  X -> (do (set *log* [X | (value *log*)]) X))

(define lookup
  _ [] -> none
  K [[K V] | _] -> [V]
  K [_ | T] -> (lookup K T))

(define memo-fib
  N -> N where (< N 2)
  N -> (let Known (lookup N (value *memo*))
         (if (= Known none)
             (remember N (+ (memo-fib (- N 1)) (memo-fib (- N 2))))
             (hd Known))))

(define remember
  N V -> (do (tick) (set *memo* [[N V] | (value *memo*)]) V))

(output "~A ~A~%" (memo-fib 60) (value *n*))
\\ Order of evaluation shows through assignments.
(output "~A~%" [(tick) (tick) (value *n*) (tick)])
(output "~A ~A~%" (- (tick) (tick)) (value *n*))
(output "~A ~A~%" (and (note true) (note false) (note true)) (value *log*))
(output "~A~%" (map (/. X (do (tick) (+ X (value *n*)))) [10 20 30]))
\\ What was assigned before a failure stays.
(output "~A ~A~%" (trap-error (do (tick) (hd (tick))) (/. E (tick))) (value *n*))
(set *next* (/. X (tick)))
(output "~A~%" ((value *next*) ok))
(let F (freeze (set *n* 100)) (output "~A ~A ~A~%" (value *n*) (thaw F) (value *n*)))
