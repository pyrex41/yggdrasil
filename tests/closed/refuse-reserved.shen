\\ expect: run: redefines: run
\\ Not a kernel function, but the kernel reserves the name.
(define run F -> (thaw F))
(output "~A~%" (run (freeze 1)))
