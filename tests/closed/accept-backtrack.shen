\\ expect: ACCEPTED
(define pick X <- (if (> X 3) X (fail))
  X -> small where (< X 0)
  _ -> mid)
(output "~A ~A ~A~%" (pick 9) (pick -1) (pick 2))
