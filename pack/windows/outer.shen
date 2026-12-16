\\ Keep this process independent of the DLLs. Windows holds them open
\\ until the worker exits. Use only the wide CRT and Windows system libraries here.
(define-foreign win.sleep io.file-win "Sleep" (uint32) --> void blocking)
(define-foreign win.current io.file-win "GetCurrentDirectoryW" (uint32 bytes) --> uint32)
(define-foreign win.temp io.file-win "GetTempPathW" (uint32 bytes) --> uint32)
(define-foreign win.exe io.file-win "GetModuleFileNameW" (pointer bytes uint32) --> uint32)
(define-foreign win.env io.file-win "GetEnvironmentVariableW" (bytes bytes uint32) --> uint32)
(shen-jit.library win.nt ["ntdll.dll"])
(define-foreign win.convert win.nt "RtlUnicodeToUTF8N"
  (bytes uint32 bytes bytes uint32) --> int32)
(define-foreign win.cd io.file-lib "_wchdir" (bytes) --> int32)
(define-foreign win.spawn io.file-lib "_wspawnl"
  (int32 bytes bytes pointer) --> int64 blocking (varargs 2))

(define win.ok
  (:result.ok X) -> X
  (:result.err E) -> (simple-error (io.error-message E)))

(define win.wide
  S -> (win.ok (io.file-native-name S)))

(define win.read
  Get ->
    (let Wide (shen-jit.bytes 65536)
         Len (Get Wide)
         Check (if (and (> Len 0) (< Len 32768)) done (simple-error "Windows path unavailable"))
         Utf8 (shen-jit.bytes 131072)
         Status (win.convert Utf8 131072 (shen-jit.bytes 4) Wide (* 2 (+ Len 1)))
         N (bytes.find Utf8 0 131072 0)
         (if (and (= Status 0) (< N 131072)) (shen-jit.bytes->string Utf8 0 N) (simple-error "invalid UTF-16 path"))))

(define win.file
  Path -> [Path (win.ok (io.read-file Path 33554432))])

(set *win-files* (map (fn win.file) ["worker.exe" "shen-process.dll" "shen-fs.dll"]))

(define win.write
  Root [Name Data] -> (win.ok (io.write-file (fs.join Root Name) Data)))

(define win.call
  Root Data ->
    (let Files (map (win.write Root) (value *win-files*))
         Enter (if (= 0 (win.cd (win.wide Root))) done (simple-error "cannot enter worker directory"))
         Request (write-to-file "request.json" (json.stringify Data []))
         Exe (win.wide (fs.join Root "worker.exe"))
         Code (win.spawn 0 Exe (win.wide "worker.exe") [])
         (if (< Code 0) (simple-error "worker failed to start") Code)))

(define win.remove
  Root Name -> (fs.remove-file-path (fs.join Root Name)))

\\ Windows can briefly retain a mapping after the process handle signals.
\\ Retry only our own files and bound the delay to two seconds.
(define win.clean
  Root Left ->
    (let Files (map (win.remove Root) ["request.json" "worker.exe" "shen-process.dll" "shen-fs.dll"])
         Result (fs.remove-directory-path Root)
         (cond ((= Result (:result.ok [])) done)
               ((= Left 0) (error "cannot clean ~A: ~A ~A" Root Files Result))
               (true (do (win.sleep 25) (win.clean Root (- Left 1)))))))

(define win.run
  Temp Caller Self Search Args ->
    (let Root (win.ok (fs.temp-directory-try Temp "shen-win-" 3))
         Outcome (trap-error [ok (win.call Root [Caller Self Search | Args])]
                   (/. E [failed (error-to-string E)]))
         Back (if (= (win.cd (win.wide Temp)) 0) done (simple-error "cannot leave worker directory"))
         Clean (win.clean Root 80)
         (if (= (hd Outcome) ok) (shen-jit.exit (hd (tl Outcome)))
             (simple-error (hd (tl Outcome))))))

(define win.variable
  Name -> (trap-error (win.read (/. B (win.env (win.wide Name) B 32768))) (/. E "")))

(define win.main
  -> (win.run (win.read (/. B (win.temp 32768 B)))
              (win.read (/. B (win.current 32768 B)))
              (win.read (/. B (win.exe [] B 32768)))
              (map (fn win.variable) ["PATH" "APPDATA" "USERPROFILE"])
              (tl (value *argv*))))
