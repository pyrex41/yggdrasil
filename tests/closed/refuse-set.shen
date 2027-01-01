\\ expect: bump: global: counter
(set counter 1)

(define bump
  -> (set counter (+ 1 (value counter))))

(output "~A~%" (bump))
