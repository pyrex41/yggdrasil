\\ expect: ACCEPTED
\\ Symbols that name no function are data. So is a failing match.
(define colour red -> warm
  blue -> cool)
(define run F -> (trap-error (thaw F) (/. E none)))
(output "~A ~A~%" (colour red) (run (freeze (colour green))))
