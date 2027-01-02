\\ expect: by-name: kernel: fn
(define by-name F X -> ((fn F) X))
(output "~A~%" (by-name a 1))
