(target "yggdrasil.shen")
(replace-expressions kernel-code
  (match (ygg.unfold-init (mapcan (fn read-kl-file) (value *kernel*))))
  (with (trap-error (value *ygg-image-code*) (/. E (original-expression)))))
(replace-expressions call-graph
  (match (trap-error (load-call-graph) (/. E (build-call-graph Code))))
  (with (value *ygg-image-graph*)))
(replace-expressions build-call-graph
  (match (save-call-graph Graph))
  (with saved))
(replace-expressions yggdrasil.facts
  (match (make-string "yggdrasil-facts: mode=~A dir=~A kernel=~A~%"
                      (ygg.mode-name Strip) Dir (ygg.len Graph)))
  (with (make-string "yggdrasil-facts: mode=~A dir=~A kernel=~A~%"
                     (ygg.mode-name Strip)
                     (trap-error (value *ygg-report-dir*) (/. E Dir))
                     (ygg.len Graph))))
