\\ expect: top: macro-after-code: double-macro
\\ Full Shen has not seen the macro when it reaches the first line.
(output "~A~%" (twice 4))
(defmacro double-macro [twice X] -> [* 2 X])
