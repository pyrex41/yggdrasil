\\ put writes through the port's native when it has one; shen.<-dict reads through
\\ the slice's own dict.kl.  A native that picks buckets by an older rule loses keys.
(define fill D [] -> D
  D [K | Ks] -> (do (put K p K D) (fill D Ks)))
(define probe D K -> (trap-error (do (shen.<-dict D K) found) (/. E missing)))
(output "~A~%" (let D (fill (shen.dict 5) [alpha beta gamma delta epsilon zeta eta theta])
  (map (/. K (probe D K)) [alpha beta gamma delta epsilon zeta eta theta])))
