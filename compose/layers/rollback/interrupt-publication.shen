(target "posix.shen")
(replace-expressions ygg.publish
  (match (ygg.move-files Names Stage Out))
  (with (do (ygg.move-files [(hd Names)] Stage Out)
            (simple-error "injected failure after first replacement"))))
