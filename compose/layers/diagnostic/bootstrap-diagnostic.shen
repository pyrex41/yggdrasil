\\ Count bootstrap expansion while preserving the returned file list.
(target "yggdrasil.shen")
(replace-expressions ygg.bootstrap-files
  (match (map (fn bootstrap) (ygg.expand-files Files)))
  (with (do (set *ygg-bootstrap-trace*
                 (+ (trap-error (value *ygg-bootstrap-trace*)
                                (/. E 0)) 1))
             (original-expression))))
