(let D (shen.dict 5)
     Put (shen.dict-> D alpha 42)
  (if (= (shen.<-dict D alpha) 42) (pr "ok" (stoutput)) (simple-error "dictionary")))
