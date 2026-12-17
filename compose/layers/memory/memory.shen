(target "yggdrasil.shen")

\\ Mirror the pinned kernel's bootstrap without opening the sibling .kl.
(insert-before ygg.kl-output ygg.bootstrap-files)
(define ygg.kl-output
  [defun fail [] _] -> [[defun fail [] shen.fail!]]
  X -> [X] where (cons? X)
  _ -> [])

(insert-before ygg.compile-source ygg.bootstrap-files)
(define ygg.compile-source
  File -> (let Forms (read-file File)
               Code (map (/. X (shen.partial (shen.shen->kl-h X))) Forms)
               [(shen.klfile File) (mapcan (fn ygg.kl-output) Code)]))

(replace-expressions ygg.bootstrap-files
  (match (fn bootstrap))
  (with (fn ygg.compile-source)))

(replace-expressions ygg.pipeline
  (match (map (fn bootstrap) SourceFiles))
  (with (map (fn ygg.compile-source) SourceFiles))
  (match (map (fn bootstrap) DynFiles))
  (with (map (fn ygg.compile-source) DynFiles))
  (match [klfiles KLFiles])
  (with [klfiles (map (fn hd) KLFiles)]))

(replace-expressions ygg.read-user-kl
  (match (read-file F))
  (with (hd (tl F))))

(replace-expressions ygg.shake-full-h
  (match (write-user-files KLFiles UserKL Dir))
  (with (write-user-files (map (fn hd) KLFiles) UserKL Dir)))
