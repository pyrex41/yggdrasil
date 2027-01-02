\\ expect: ACCEPTED
\\ Symbols that name no function are data. So is a failing match.
(define colour red -> warm
  blue -> cool)
(define attempt F -> (trap-error (thaw F) (/. E none)))
(output "~A ~A ~A~%" (colour red) (attempt (freeze (colour green))) (attempt (freeze (colour blue))))
