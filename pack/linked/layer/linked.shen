(target "pack.shen")
(prepend-rules pack.exclude
  "shen-fs.so" -> true
  "shen-process.so" -> true)
