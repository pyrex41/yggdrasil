\\ expect: name: primitive: intern
(define name S -> (intern S))
(output "~A~%" (name "a"))
