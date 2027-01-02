\\ expect: top: called-before-definition: later
\\ Full Shen stops at the second line: later does not exist yet.
(define f X -> (later X))
(output "~A~%" (f 1))
(define later X -> (+ X 1))
