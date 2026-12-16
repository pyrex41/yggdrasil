(target "thorn-program.shen")
(replace-expressions thorn.program.build
  (match (shen-jit.save-closed Target thorn.program.main
           [[] (mapcan (fn thorn.program.dispatch) (value thorn.*predicates*))]))
  (with (do (set shen-jit.*free-prolog-vectors* [])
            (original-expression))))
