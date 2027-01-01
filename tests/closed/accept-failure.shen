\\ expect: ACCEPTED
\\ Writes a line, then ends in an error that nothing handles.
(define colour red -> warm)
(output "~S~%" ["a" | b])
(output "~A~%" (colour green))
(output "not reached~%")
