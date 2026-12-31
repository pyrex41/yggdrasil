(define yf.bytes
  S -> (map (/. C (string->n C)) (explode S)))

(define yf.test
  B R A -> (trap-error (yf.verify (yf.bytes B) (yf.bytes R) (yf.bytes A))
                       (/. E false)))

(define yf.form
  S -> (@s S (n->string 10) (n->string 10)))

(define yf.require
  true -> true
  _ -> (simple-error "unexpected byte admission"))

(define yf.example
  -> (let Init (yf.form "(defun shen.initialise () (do (yg.start) true))")
          Start (yf.form "(defun yg.start () true)")
          Dead (@s (yf.form "(defun yg.a () (do (yg.b) true))")
                   (yf.form "(defun yg.b () (do (yg.a) true))"))
          Live (yf.form "(defun yg.live () (do (yg.live) true))")
          Bad (yf.form "(defun yg.live () (do (yg.a) true))")
          A (yf.form "(yg.live)")
          B (@s Init Dead Start Live)
          R (@s Init Start Live)
    (do (yf.require (yf.test B R A))
        (yf.require (yf.test B R (yf.form "(yg.start)")))
        (yf.require (not (yf.test B R (@s A (yf.form "(yg.a)")))))
        (yf.require (not (yf.test (@s Init Dead Start Bad) (@s Init Start Bad) A)))
        (yf.require (not (yf.test B (@s Init Live) A)))
        (yf.require (not (yf.test B (@s Start Live) A)))
        (yf.require (not (yf.test B (@s Start Init Live) A)))
        (yf.require (not (yf.test B (@s Init Start Bad) A)))
        (yf.require (not (yf.test B R (yf.form "(yg.live 1)"))))
        (yf.require (not (yf.test B R (yf.form "(eval-kl)"))))
        (yf.require (not (yf.test B R (@s A "junk"))))
        (output "direct-1 byte checks passed~%"))))

(yf.example)
