\\ expect: ACCEPTED
\\ Both ways of giving a type that full Shen can load.
(define double
  {number --> number}
  X -> (* 2 X))
(declare shout [string --> string])
(define shout S -> (cn S "!"))
(output "~A~%" (shout (str (double 21))))
