(target "pack.shen")
(insert-before pack.exclude pack.entry)
(define pack.exclude
  Name -> (element? Name ["ygg-image" "yggdrasil"]))

(insert-before pack.command pack.launch)
(define pack.command
  Root Caller Args -> (ygg.launch ["" Caller Root | Args]))

(target "posix.shen")
(replace-expressions ygg.run-in
  (match (process.run Self [Self Caller Work "check" "--host" "builtin" (hd (hd (tl Request)))]
           (buffer.new 0) [[timeout 120000] [stdout-limit 1048576] [stderr-limit 1048576]]))
  (with (process.run (pack.self) ["check" "--host" "builtin" (ygg.absolute Caller (hd (hd (tl Request))))]
          (buffer.new 0) [[timeout 120000] [stdout-limit 1048576] [stderr-limit 1048576]])))
