\\ expect: top: kernel: declare
\\ The type is not a list, so this calls a function named string. Full Shen
\\ stops here with an error.
(declare shout (string --> string))
(define shout S -> (cn S "!"))
(output "~A~%" (shout "a"))
