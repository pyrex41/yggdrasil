(target "thorn-program.shen")
(replace-expressions thorn.program.build
  (match (thorn.program.prepare))
  (with (do (original-expression) (post.inspect (tl Parts)))))

(insert-before post.visit thorn.program.build)
(define post.visit
  [] Seen Rows -> Rows
  [F | Fs] Seen Rows -> (post.visit Fs Seen Rows) where (element? F Seen)
  [F | Fs] Seen Rows ->
    (let Form (trap-error (ps F) (/. E []))
         Calls (if (= Form []) [] (function-calls (hd (tl (tl (tl Form))))))
         (post.visit (append Calls Fs) [F | Seen]
           (if (= Form []) Rows [[F | Calls] | Rows]))))

(insert-before post.report thorn.program.build)
(define post.report
  File Roots Rows ->
    (let Symbols (reach Roots [] Rows)
         Sink (open File out)
         Write (map (/. Row (if (element? (hd Row) Symbols)
                                (pr (make-string "~A~%" (hd Row)) Sink) skip)) Rows)
         Close (close Sink)
         (length Symbols)))

(insert-before post.inspect thorn.program.build)
(define post.inspect
  Queries ->
    (let Dispatch (mapcan (fn thorn.program.dispatch) (value thorn.*predicates*))
         Basic [thorn.program.main | (map (/. D (hd (tl D))) Dispatch)]
         Extra [thorn.memo.query thorn.scan.fallback | (function-calls Queries)]
         Roots (append Basic Extra)
         Rows (post.visit Roots [] [])
         Before (post.report "basic.txt" Basic Rows)
         After (post.report "extra.txt" Roots Rows)
         (output "symbols ~A -> ~A dispatch ~A free vectors ~A~%"
             Before After (length Dispatch) (length (value shen-jit.*free-prolog-vectors*)))))
