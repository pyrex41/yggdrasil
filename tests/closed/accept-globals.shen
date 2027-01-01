\\ expect: ACCEPTED
(set *rates* [[gold 3] [silver 2] [other 1]])

(define rate
  Kind -> (rate-in Kind (value *rates*)))

(define rate-in
  _ [[_ Rate]] -> Rate
  Kind [[Kind Rate] | _] -> Rate
  Kind [_ | Rates] -> (rate-in Kind Rates))

(define table
  0 -> []
  N -> [(* N (rate gold)) | (table (- N 1))])

(set *table* (table 5))
(set *count* (length (value *table*)))
(set *scale* (/. X (* X (value *count*))))
(output "~A ~A ~S~%" (value *table*) (value *count*) *count*)
(output "~A~%" (map (value *scale*) (value *table*)))

\\ Assigning again is an ordinary step in source order.
(set *count* (+ 1 (value *count*)))
(output "~A ~A~%" (value *count*) ((value *scale*) 2))
(set *rates* [[other 9]])
(output "~A ~A~%" (rate gold) (value *table*))
(set *text* (trap-error (hd []) (/. E "caught")))
(output "~S ~S~%" (value *text*) (rate silver))
