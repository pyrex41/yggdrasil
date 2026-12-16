(target "thorn-program.shen")

\\ PR 28 only. The one idle vector must be a fresh vector with a contiguous
\\ prefix of cleared bindings. Never discard arbitrarily shaped data.
(insert-before post.cleared thorn.program.main)
(define post.cleared
  V I N -> I where (or (= I N) (not (shen-jit.same? shen.-null- (<-address V I))))
  V I N -> (post.cleared V (+ I 1) N))

(insert-before post.unused thorn.program.main)
(define post.unused
  _ N N -> true
  V I N -> (and (shen-jit.same? (fail) (<-address V I))
                (post.unused V (+ I 1) N)))

(insert-before post.pack thorn.program.main)
(define post.pack
  [V] N ->
    (let End (post.cleared V 2 N)
      (if (post.unused V End N)
          (do (set shen-jit.*free-prolog-vectors* []) End) 0))
    where (and (>= N 2)
               (trap-error
                 (and (= shen.print-prolog-vector (<-address V 0))
                      (= 2 (<-address V 1))
                      (do (<-address V (- N 1)) true)
                      (trap-error (do (<-address V N) false) (/. E true)))
                 (/. E false)))
  _ _ -> 0)

(insert-before post.restore thorn.program.main)
(define post.restore
  V 2 -> V
  V End -> (post.restore (address-> V (- End 1) shen.-null-) (- End 1)))

(replace-expressions thorn.program.build
  (match (thorn.program.prepare))
  (with (do (original-expression)
            (set post.*end* (post.pack (value shen-jit.*free-prolog-vectors*)
                                       (value shen.*prolog-memory*))))))

(replace-expressions thorn.program.main
  (match (thorn.program.run (value thorn.program.queries)))
  (with (do (if (= 0 (value post.*end*)) skip
                (set shen-jit.*free-prolog-vectors*
                     [(post.restore (shen-jit.new-prolog-vector) (value post.*end*))]))
            (original-expression))))
