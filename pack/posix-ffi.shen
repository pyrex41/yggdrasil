(shen-jit.library pack.libc [])
(define-foreign pack.cwd pack.libc "getcwd" (bytes int64) --> string)
(define-foreign pack.enter pack.libc "chdir" (string) --> int32)
