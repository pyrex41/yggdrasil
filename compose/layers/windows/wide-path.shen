(target "posix.shen")
\\ Use the runtime's UTF-16 file name conversion and the Windows wide CRT.
(override (call define-foreign))
(define-foreign ygg.wchdir io.file-lib "_wchdir" (bytes) --> int32)
(replace-expressions ygg.run-in
  (match (ygg.chdir Caller))
  (with (ygg.wchdir (ygg.unwrap (io.file-native-name Caller)))))
