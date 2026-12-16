\\ Snapshot a trusted release tree in the builder. The operating system
\\ still needs real paths for runtime data and shared libraries.
(shen-jit.library pack.libc [])
(define-foreign pack.cwd pack.libc "getcwd" (bytes int64) --> string)
(define-foreign pack.enter pack.libc "chdir" (string) --> int32)

(define pack.ok
  (:result.ok X) -> X
  (:result.err E) -> (simple-error (io.error-message E)))

(define pack.collect
  Dir -> (mapcan (pack.entry Dir) (pack.ok (fs.entries (fs.join "app" Dir) []))))

(define pack.entry
  Dir (@p Name directory) ->
    (let Path (fs.join Dir Name) [[Path []] | (pack.collect Path)])
  "." (@p Name file) -> [] where (pack.exclude Name)
  Dir (@p Name file) ->
    (let Path (fs.join Dir Name)
         [[Path (pack.ok (io.read-file (fs.join "app" Path) 33554432))]])
  _ _ -> (simple-error "unexpected release file kind"))

(set *pack-files* (pack.collect "."))

\\ Avoid resolving a relative path through a filesystem adapter before
\\ entering the private tree. Only the absolute POSIX branch uses libc alone.
(define pack.temp
  [(@s "/" Tail)] -> (cn "/" Tail)
  _ -> "/tmp")

(define pack.unpack
  Root [Path []] -> (pack.ok (fs.mkdir (fs.join Root Path)))
  Root [Path Data] -> (pack.ok (io.write-file (fs.join Root Path) Data)))

(define pack.undo
  Root [Path []] -> (fs.remove-directory (fs.join Root Path))
  Root [Path _] -> (fs.remove-file (fs.join Root Path)))

(define pack.prepare
  Root ->
    (trap-error
      (do (map (pack.unpack Root) (value *pack-files*))
          (if (= 0 (pack.enter Root)) done (simple-error "cannot enter private directory")))
      (/. E (do (map (pack.undo Root) (reverse (value *pack-files*)))
                (fs.remove-directory Root)
                (simple-error (error-to-string E))))))

(define pack.discard
  Path -> (if (= directory (fs.kind (pack.ok (fs.lstat Path))))
              (do (map (/. Name (pack.discard (fs.join Path Name))) (pack.ok (fs.list Path [])))
                  (pack.ok (fs.remove-directory Path)))
              (pack.ok (fs.remove-file Path))))

(define pack.clean
  Root -> (if (= 0 (pack.enter Root)) (pack.discard Root)
              (simple-error "cannot return to private directory")))

\\ Keep the shell's spelling for a linked working directory only when
\\ it names the directory we actually started in.
(define pack.caller
  Physical [(@s "/" Tail)] ->
    (let Logical (cn "/" Tail)
         (if (= (:result.ok Physical) (fs.real-path Logical)) Logical Physical))
  Physical _ -> Physical)

(define pack.launch
  Caller Args ->
    (let Root (pack.ok (fs.temp-directory (pack.temp (fs.getenv "TMPDIR")) "shen-app-"))
         Ready (pack.prepare Root)
         Outcome (trap-error (do (pack.command Root (pack.caller Caller (fs.getenv "PWD")) Args) [ok])
                   (/. E [failed (error-to-string E)]))
         Clean (pack.clean Root)
         (if (= (hd Outcome) ok) done
             (simple-error (hd (tl Outcome)))))
    where (string? Caller)
  _ _ -> (simple-error "cannot determine caller directory"))

(define pack.main
  -> (do (set shen.*gensym* (value *pack-symbol-base*)) (pack.launch (pack.cwd (shen-jit.bytes 8192) 8192) (tl (value *argv*)))))
