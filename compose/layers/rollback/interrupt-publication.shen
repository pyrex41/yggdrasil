(target "posix.shen")
(replace-expressions ygg.publish
  (match (ygg.file-step Stage Out Backup Op))
  (with (if (= Op ["place" (hd (tl Names))])
            "injected failure after first replacement"
            (ygg.file-step Stage Out Backup Op))))
