\\ The theorem rests on nothing but the kernel's rules and its three axioms.
(if (and (= (hol.axioms) [eta select infinity])
         (empty? (hol.thm-hyps (hol.thm replace)))
         (empty? (hol.thm-hyps (hol.thm assumptions-hold))))
    (output "AXIOMS ~A~%" (hol.axioms))
    (error "unexpected axioms or assumptions: ~A" (hol.axioms)))
