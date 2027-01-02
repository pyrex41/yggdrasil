\\ expect: pick: name-as-value: reverse
\\ The name travels through data and is applied somewhere else.
(define pick -> [reverse])
(define ap [F] X -> (F X))
(output "~A~%" (ap (pick) [1 2]))
