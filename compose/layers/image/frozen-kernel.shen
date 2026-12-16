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
