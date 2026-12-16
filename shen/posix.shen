\\ Resolve upstream adapters in the installation before returning to the
\\ caller's directory. Shen's cd changes a path prefix, not the OS cwd.
(shen-jit.library ygg.libc [])
(define-foreign ygg.chdir ygg.libc "chdir" (string) --> int32)

(define ygg.posix-main
  -> (ygg.launch (tl (value *argv*))))

(define ygg.launch
  [Self Caller | Args] -> (ygg.start Args (ygg.run-in Self Caller)))

(define ygg.records
  "" Line Acc -> (ygg.record Line Acc)
  (@s C Rest) Line Acc -> (ygg.records Rest "" (ygg.record Line Acc)) where (= C (n->string 10))
  (@s C Rest) Line Acc -> (ygg.records Rest (cn Line C) Acc))

(define ygg.record
  (@s C Rest) Acc -> (ygg.record Rest Acc) where (element? C [" " (n->string 9) (n->string 13)])
  (@s "yggdrasil-check:" Rest) Acc -> [(cn "yggdrasil-check:" Rest) | Acc]
  _ Acc -> Acc)

(define ygg.confirm
  (:result.err E) -> (error "typecheck process failed ~A" E)
  (:result.ok R) ->
    (let Text (buffer.string (process.output-bytes R))
         Errors (buffer.string (process.error-bytes R))
         Evidence (ygg.check-evidence (ygg.records Text "" (ygg.records Errors "" [])))
         (if (and (process.success? R) (= Evidence [(value *kernel-version*)]))
             ["builtin" (value *kernel-version*)]
             (do (pr Text (sterror)) (pr Errors (sterror))
                 (simple-error "typecheck failed")))))

(define ygg.prepare
  (:result.ok _) -> done
  (:result.err E) -> (simple-error (io.error-message E)))

(define ygg.output-dir
  Caller [Mode _ Dir | _] -> (ygg.prepare (fs.mkdirs (ygg.absolute Caller Dir)))
    where (element? Mode [shake facts])
  _ _ -> done)

(define ygg.absolute
  _ (@s "/" Path) -> (cn "/" Path)
  Caller Path -> (fs.join Caller Path))

(define ygg.run-in
  Self Caller Checked Request ->
    (let Proof (if Checked
                 (ygg.confirm (process.run Self [Self Caller "check" (hd (hd (tl Request)))]
                   (buffer.new 0) [[timeout 120000] [stdout-limit 1048576] [stderr-limit 1048576]]))
                 [])
         Ready (ygg.output-dir Caller Request)
         (if (= 0 (ygg.chdir Caller))
             (yggdrasil.dispatch (append Request Proof))
             (error "cannot enter ~A" Caller))))
