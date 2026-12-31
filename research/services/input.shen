(if (= (read-byte (stinput)) 65) (pr "ok" (stoutput)) (simple-error "input"))
