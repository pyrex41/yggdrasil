\\ expect: ACCEPTED
(define att F -> (trap-error (thaw F) (/. E (error-to-string E))))
(output "~A~%" (att (freeze (simple-error "boom"))))
(output "~A~%" (att (freeze (error "n ~A" [1 2]))))
(output "~A~%" (att (freeze (append a b))))
(output "~A~%" (att (freeze (/ 1 0))))
(output "~A~%" (att (freeze (hd 5))))
