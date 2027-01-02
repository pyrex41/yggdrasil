\\ The theorems rest on nothing but the kernel's rules and its three axioms.
(if (and (= (hol.axioms) [eta select infinity])
         (empty? (hol.thm-hyps (hol.thm closed-profile)))
         (empty? (hol.thm-hyps (hol.thm one-answer))))
    (output "AXIOMS ~A~%" (hol.axioms))
    (error "unexpected axioms or assumptions: ~A" (hol.axioms)))
