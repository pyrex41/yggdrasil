(target "thorn-program.shen")
\\ This is a veto, never a proof of absence. Check setup and queries, plus
\\ saved function bodies for user code reachable through named calls.
(insert-before post.observer? thorn.program.build)
(define post.observer?
  Parts ->
    (let Names (function-calls Parts)
         Unsafe [shen-jit.*free-prolog-vectors* shen-jit.same? intern concat
                 eval eval-kl load read-from-string]
         (or (not (= [] (intersection Names Unsafe)))
             (element? shen-jit.*free-prolog-vectors*
                       (reach Names [] (post.visit Names [] []))))))

(replace-expressions thorn.program.build
  (match (post.pack (value shen-jit.*free-prolog-vectors*) (value shen.*prolog-memory*)))
  (with (if (post.observer? Parts) 0 (original-expression))))
