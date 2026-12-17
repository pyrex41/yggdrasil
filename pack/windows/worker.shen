(define-foreign pack.chdir io.file-lib "_wchdir" (bytes) --> int32)

(define pack.enter
  Root -> (let Code (pack.chdir (pack.ok (io.file-native-name Root)))
               (if (and (= 0 Code) (not (= Root (value *pack-home*))))
                   (do (write-to-file "environment.json" (json.stringify (value *pack-environment*) [])) Code)
                   Code)))

(define pack.self
  -> (value *pack-exe*))

(define pack.start
  [Caller Exe Environment | Args] ->
    (do (set *pack-exe* Exe)
        (set *pack-environment* Environment)
        (set *pack-home* (pack.ok (fs.real-path ".")))
        (process.abi)
        (pack.launch Caller Args)))
