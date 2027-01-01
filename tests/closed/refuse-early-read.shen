\\ expect: top: read-before-assignment: *limit*
(define over?
  X -> (> X (value *limit*)))

(output "~A~%" (over? 3))

(set *limit* 2)
