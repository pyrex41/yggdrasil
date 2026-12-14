(define choose
  X -> (if (if X false true) left right))

(define classify
  X -> (if (if (< X 0) false true) nonnegative negative))

(define reciprocal
  X -> (if (if (= X 0) false true) (/ 1 X) zero))
