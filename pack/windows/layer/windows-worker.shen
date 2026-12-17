(target "pack.shen")

(override pack.temp)
(define pack.temp
  _ -> (value *pack-home*))

(override pack.clean)
(define pack.clean
  Root -> (if (= 0 (pack.enter (value *pack-home*))) (pack.discard Root)
              (simple-error "cannot leave data directory")))

(override pack.main)
(define pack.main
  -> (do (set shen.*gensym* (value *pack-symbol-base*))
         (pack.start (json.parse (read-file-as-string "request.json") []))))
