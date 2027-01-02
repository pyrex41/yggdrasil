\\ expect: ACCEPTED
(define w (@s "x" Rest) -> Rest
  (@s C "") -> C
  _ -> none)
(output "~A ~A ~A~%" (w "xyz") (w "q") (w "qq"))
