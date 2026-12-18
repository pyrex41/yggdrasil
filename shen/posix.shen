\\ Resolve upstream adapters in the installation before returning to the
\\ caller's directory. Shen's cd changes a path prefix, not the OS cwd.
(shen-jit.library ygg.libc [])
(define-foreign ygg.chdir ygg.libc "chdir" (string) --> int32)

(define ygg.posix-main
  -> (ygg.launch (tl (value *argv*))))

(define ygg.launch
  [Self Caller Work | Args] -> (ygg.start Args (ygg.run-in Self Caller Work)
    (ygg.default-host Caller (ygg.host-settings (ygg.host-env)))))

(define ygg.host-settings
  [] -> []
  [Name | Names] -> (append (fs.getenv Name) (ygg.host-settings Names)))

(define ygg.default-host
  _ [] -> "builtin"
  _ ["builtin" | _] -> "builtin"
  Caller [Host | Hosts] ->
    (let Command (ygg.host-args Caller Host)
         (if (and (not (= [] Command)) (= (:result.ok true) (fs.exists? (hd Command))))
             Host (ygg.default-host Caller Hosts))))

(define ygg.host-args
  Caller Host ->
    (let Path (ygg.absolute Caller Host)
         (if (and (not (= Host "")) (= (:result.ok true) (fs.exists? Path))) [Path]
             (ygg.launch-args Caller (ygg.tokens Host "" [] (ygg.spaces))))))

(define ygg.launch-args
  _ [] -> []
  Caller [Bin | Prefix] ->
    [(if (element? "/" (explode Bin)) (ygg.absolute Caller Bin) Bin) | Prefix])

(define ygg.records
  Text Acc -> (ygg.scan-records Text 0 (shen-jit.bytes-length Text) (bytes.class [9 11 12 13 32]) (hd (ygg.marker ["check"])) Acc))

(define ygg.scan-records
  _ At End _ _ Acc -> Acc where (>= At End)
  Text At End Spaces Marker Acc ->
    (let Stop (bytes.find Text At End 10)
         Start (bytes.span Text At Stop Spaces)
         Limit (bytes.span-back Text Start Stop Spaces)
         Line (shen-jit.bytes->string Text Start (- Limit Start))
         (ygg.scan-records Text (+ Stop 1) End Spaces Marker
           (if (or (= Line Marker) (not (= "" (ygg.suffix Marker Line)))) [Line | Acc] Acc))))

(define ygg.confirm
  (:result.err E) -> (error "typecheck process failed ~A" E)
  (:result.ok R) ->
    (let Text (buffer.string (process.output-bytes R))
         Errors (buffer.string (process.error-bytes R))
         Evidence (ygg.check-evidence (ygg.records Text (ygg.records Errors [])))
         (if (and (process.success? R) (= Evidence [(value *kernel-version*)]))
             [(value *ygg-host*) (value *kernel-version*)]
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
  _ Caller Work Checked Request -> (ygg.external Caller Work Checked Request)
    where (not (= (value *ygg-host*) "builtin"))
  Self Caller Work Checked Request ->
    (let Proof (if Checked
                 (ygg.confirm (process.run Self [Self Caller Work "check" "--host" "builtin" (hd (hd (tl Request)))]
                   (buffer.new 0) [[timeout 120000] [stdout-limit 1048576] [stderr-limit 1048576]]))
                 [])
         Ready (ygg.output-dir Caller Request)
         (if (= 0 (ygg.chdir Caller))
             (ygg.export-request "builtin" Work Caller Request Proof)
             (error "cannot enter ~A" Caller))))

(define ygg.target
  Caller Mode Dest -> (ygg.absolute Caller Dest) where (element? Mode [shake facts])
  _ why-trace Dest -> (str Dest)
  _ _ Dest -> Dest)

(define ygg.host-call
  Style Work Expr -> (ygg.materialize-host Work (ygg.host-plan [Style Expr])))

(define ygg.materialize-host
  Work ["driver" Content] ->
    (let Driver (fs.join Work "driver.shen")
         Saved (write-to-file Driver Content)
         [Driver])
  _ Args -> Args)

(define ygg.host-limit
  ["self"] -> 1790000
  ["1"] -> 590000
  _ -> 295000)

(define ygg.invoke
  Host Work Caller [Mode [File] Dest Full Prune Reads] Proof ->
    (let Target (ygg.target Caller Mode Dest)
         HostArgs (ygg.host-args Caller Host)
         Valid (if (= [] HostArgs) (simple-error "empty host command") true)
         Bin (hd HostArgs)
         Prefix (tl HostArgs)
         Args [(str Mode) (ygg.absolute Caller File) Target (str Full) (str Prune)
               | (append Proof (map (fn str) Reads))]
         Expr (hd (ygg.expression Args))
         (process.run Bin (append Prefix (ygg.host-call (value *ygg-eval-style*) Work Expr))
           (buffer.new 0) [[cwd Work] [timeout (ygg.host-limit (fs.getenv "YGGDRASIL_LONG_HOST"))] [stdout-limit 4194304] [stderr-limit 1048576]])))

(define ygg.artifact
  _ (:result.ok Info) -> done where (and (= file (fs.kind Info)) (> (fs.size Info) 0))
  Path _ -> (error "missing or empty artifact ~A" Path))

(define ygg.regular
  _ (:result.ok Info) -> done where (= file (fs.kind Info))
  Path _ -> (error "missing or invalid export file ~A" Path))

(define ygg.users-present
  Dir -> (let Report (read-file-as-string (fs.join Dir "yggdrasil.manifest.txt"))
              Lines (ygg.tokens Report "" [] [(n->string 10) (n->string 13)])
              Version (if (= [(value *kernel-version*)] (ygg.export-version Lines))
                          true (simple-error "wrong or ambiguous kernel version"))
              Names (ygg.export-users Lines)
              Files (ygg.unwrap (fs.list Dir []))
              Valid (if (= Names []) (simple-error "shake manifest has no user entries") true)
              (let Checked (if (= [] (ygg.check-inventory (ygg.shake-files Names) Files)) true
                           (simple-error "invalid or missing user artifact inventory"))
                  (ygg.mapc (/. N (if (and (not (= N "kernel.kl")) (= ".kl" (fs.extension N)))
                                      done (error "invalid or missing user artifact ~A" N))) Names))))

(define ygg.require-inventory
  [] -> done
  [Problem] -> (simple-error Problem))

(define ygg.verify-output
  Caller [facts _ Dir | _] ->
    (let Files (ygg.unwrap (fs.list (ygg.absolute Caller Dir) []))
         Valid (ygg.require-inventory (ygg.check-inventory (ygg.fact-files (ygg.fact-relations [])) Files))
         (ygg.mapc (/. Rel (let Path (fs.join (ygg.absolute Caller Dir) (cn Rel ".facts"))
                            (ygg.regular Path (fs.lstat Path))))
              (ygg.fact-relations [])))
  Caller [shake _ Dir | _] ->
    (do (ygg.mapc (/. Name (let Path (fs.join (ygg.absolute Caller Dir) Name)
                           (ygg.artifact Path (fs.lstat Path))))
              (ygg.shake-files []))
        (ygg.users-present (ygg.absolute Caller Dir)))
  _ _ -> done)

(define ygg.report-path
  "" _ _ -> ""
  S Stage Out -> (cn Out (ygg.suffix Stage S)) where (not (= "" (ygg.suffix Stage S)))
  (@s C R) Stage Out -> (cn C (ygg.report-path R Stage Out)))

(define ygg.report
  [facts _ Stage | _] Out S -> (ygg.report-path S Stage Out)
  _ _ S -> S)

(define ygg.external-result
  _ _ _ (:result.err E) -> (error "external process failed ~A" E)
  Caller Request Out (:result.ok R) ->
    (let Text (buffer.string (process.output-bytes R))
         Errors (buffer.string (process.error-bytes R))
         Printed (do (pr (ygg.report Request Out Text) (stoutput)) (pr Errors (sterror)))
         (cond ((not (process.success? R)) (simple-error "external host failed"))
               ((= (hd Request) check) (do (ygg.confirm (:result.ok R)) done))
               ((or (ygg.failed Text) (ygg.failed Errors)) (simple-error "external shake failed"))
               (true (ygg.verify-output Caller Request)))))

(define ygg.failed
  "" -> false
  (@s "yggdrasil-shake: FAIL" _) -> true
  S -> (ygg.failed (tlstr S)))

(define ygg.external
  Caller Work Checked Request ->
    (let Host (value *ygg-host*)
         Proof (if Checked (ygg.confirm (ygg.invoke Host Work Caller
                            [check (hd (tl Request)) "" false false []] ["" ""])) ["" ""])
         Ready (ygg.output-dir Caller Request)
         (ygg.export-request Host Work Caller Request Proof)))

(define ygg.unwrap
  (:result.ok X) -> X
  (:result.err E) -> (simple-error (io.error-message E)))

(define ygg.export-request
  Host Work Caller [Mode Files Dest | Rest] Proof ->
    (let Out (ygg.absolute Caller Dest)
         Stage (ygg.unwrap (fs.temp-directory Out ".ygg-export-"))
         Display (set *ygg-report-dir* Out)
         Request [Mode Files Stage | Rest]
         (trap-error
           (do (if (= Host "builtin") (do (yggdrasil.dispatch (append Request Proof)) (ygg.verify-output Caller Request))
                   (ygg.external-result Caller Request Out (ygg.invoke Host Work Caller Request Proof)))
               (ygg.publish Stage Out))
           (/. E (do (ygg.clean-export Stage) (simple-error (error-to-string E))))))
    where (element? Mode [shake facts])
  "builtin" _ _ Request Proof -> (yggdrasil.dispatch (append Request Proof))
  Host Work Caller Request Proof ->
    (ygg.external-result Caller Request "" (ygg.invoke Host Work Caller Request Proof)))

(define ygg.publish
  Stage Out ->
    (let Names (ygg.unwrap (fs.list Stage []))
         Verified (ygg.mapc (/. Name (let Path (fs.join Stage Name)
                                          (ygg.regular Path (fs.lstat Path)))) Names)
         Existing (ygg.unwrap (fs.list Out []))
         Old (ygg.filter (/. N (element? N Existing)) Names)
         Safe (ygg.mapc (/. N (let Path (fs.join Out N) (ygg.regular Path (fs.lstat Path)))) Old)
         Checked (if (element? "yggdrasil.manifest.txt" Old)
                     (ygg.previous Out Names Existing) done)
         Backup (ygg.unwrap (fs.temp-directory Out ".ygg-backup-"))
         Result (ygg.save-export Old Names [] (/. Op (ygg.file-step Stage Out Backup Op)))
         (if (= Result "") (ygg.prepare (fs.remove-directory Stage)) (simple-error Result))))

(define ygg.file-step
  Stage Out Backup Op ->
    (trap-error (do (ygg.prepare (ygg.file-move Stage Out Backup Op)) "")
                (/. Error (error-to-string Error))))

(define ygg.file-move
  _ Out Backup ["save" N] -> (fs.replace (fs.join Out N) (fs.join Backup N))
  Stage Out _ ["place" N] -> (fs.replace (fs.join Stage N) (fs.join Out N))
  _ Out _ ["remove" N] -> (fs.remove-file (fs.join Out N))
  _ Out Backup ["restore" N] -> (fs.replace (fs.join Backup N) (fs.join Out N))
  _ _ Backup ["discard" N] -> (fs.remove-file (fs.join Backup N))
  _ _ Backup ["close" ""] -> (fs.remove-directory Backup))

(define ygg.previous
  Out Names Existing ->
    (let Report (read-file-as-string (fs.join Out "yggdrasil.manifest.txt"))
         Lines (ygg.tokens Report "" [] [(n->string 10) (n->string 13)])
         Plan (ygg.previous-only Lines Names)
         Valid (if (= (hd Plan) "ok") true (simple-error (hd Plan)))
         (ygg.mapc (/. N (if (element? N Existing)
                             (error "previous export contains ~A, use a fresh directory" N) done))
                   (tl Plan))))

(define ygg.clean-export
  Stage -> (do (ygg.mapc (/. Name (fs.remove-file (fs.join Stage Name))) (ygg.unwrap (fs.list Stage [])))
               (fs.remove-directory Stage)))
