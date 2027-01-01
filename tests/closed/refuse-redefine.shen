\\ expect: rest-of: redefines: rest-of
(define rest-of X -> X)
(define rest-of X -> [X])
(output "~A~%" (rest-of 1))
