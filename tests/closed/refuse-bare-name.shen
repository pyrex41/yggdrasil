\\ expect: top: name-as-value: inc
(define inc X -> (+ X 1))
(output "~A~%" (map inc [1 2]))
