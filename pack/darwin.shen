(define-foreign pack.pid pack.libc "getpid" () --> int32)
(define-foreign pack.path pack.libc "proc_pidpath" (int32 bytes uint32) --> int32)

(define pack.self
  -> (let Buffer (shen-jit.bytes 4096)
          N (pack.path (pack.pid) Buffer 4096)
          (if (> N 0) (shen-jit.bytes->string Buffer 0 N)
              (simple-error "cannot locate executable"))))
