(target "pack.shen")
(insert-before pack.executable pack.unpack)
(define pack.executable
  Path -> (= "ygg-image" (fs.name Path)))

(insert-before pack.command pack.launch)
(define pack.command
  Root Caller Args ->
    (let Image (fs.join Root "ygg-image")
         [Image Image Caller Root | Args]))
