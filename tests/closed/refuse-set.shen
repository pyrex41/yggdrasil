\\ expect: start: not-assigned-at-top: *counter*
(define start
  -> (set *counter* 1))

(start)
(output "~A~%" (value *counter*))
