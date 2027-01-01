\\ expect: ACCEPTED
(output "~A ~A ~A ~A~%" (nth 2 [a b c]) (element? b [a b]) (difference [1 2 3] [2]) (union [1] [1 2]))
(output "~A ~A ~A ~A~%" (occurrences a [a [a]]) (sum [1 2 3]) (mapcan (/. X [X X]) [1 2]) (length [1 2]))
(output "~A ~A ~A~%" (head [1]) (explode "ab") (intersection [1 2] [2]))
