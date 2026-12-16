\\ Run at image creation with the verified kernel present. The executable
\\ carries both the parsed definitions and their dependency graph.
(set *ygg-image-kernels* (read-file-as-string "kernels.txt"))
(set *ygg-image-code* (kernel-code))
(set *ygg-image-graph* (build-call-graph (value *ygg-image-code*)))

(define ygg.image-main
  -> (ygg.start (tl (value *argv*)) (fn ygg.bare) "builtin"))

(define ygg.bare
  true _ -> (simple-error "--typecheck requires the process-enabled image")
  false Request -> (if (= "builtin" (value *ygg-host*)) (yggdrasil.dispatch Request)
                        (simple-error "external hosts require the process-enabled image")))

(define ygg.start
  Args Run Default -> (do (set *ygg-run* Run)
         (set *ygg-checked* false)
         (set *ygg-host* Default)
         (set *ygg-eval-style* "sub")
         (ygg.mapc (/. Row (put (hd Row) defp true)) (value *ygg-image-graph*))
         (ygg.image-run (ygg.command-plan Args))))

(define ygg.style
  Style -> (set *ygg-eval-style* Style) where (element? Style ["sub" "positional"])
  Style -> (error "unsupported eval style ~A" Style))

(define ygg.image-run
  ["kernels"] -> (pr (value *ygg-image-kernels*) (stoutput))
  ["error" Message] -> (simple-error Message)
  ["quote" Prefix Value Tail] -> (simple-error (ygg.cat [Prefix (n->string 34) Value (n->string 34) Tail]))
  ["ok" Mode "" Host Style Kernel Trace Checked Prune Full Reads | Files] ->
    (do (if (= Host "") done (set *ygg-host* Host))
        (ygg.style Style)
        (if (or (= Kernel "") (= Kernel (value *kernel-version*))) done
            (error "unsupported kernel ~A" Kernel))
        (set *ygg-checked* (= Checked "true"))
        (ygg.image-command Mode Files Trace (= Full "true") (= Prune "true")
          (ygg.image-reads (ygg.port-reads [Reads]))))
  ["ok" _ Usage | _] -> (simple-error Usage))

(define ygg.image-command
  "shake" [File Dir] _ F P R -> (ygg.execute [shake [File] Dir F P R])
  "facts" [File Dir] _ _ _ R -> (ygg.execute [facts [File] Dir false false R])
  "why" [File] "" _ _ _ -> (ygg.execute [why [File] "" false false []])
  "why" [File] Target _ _ _ -> (ygg.execute [why-trace [File] (intern Target) false false []])
  "check" [File] _ _ _ _ -> (if (= done (ygg.execute [check [File] "" false false []]))
                                 done (simple-error "typecheck failed"))
  _ _ _ _ _ _ -> (simple-error "unsupported image arguments"))

(define ygg.spaces
  -> [" " (n->string 9) (n->string 10) (n->string 11) (n->string 12) (n->string 13)])

(define ygg.tokens
  "" S Acc Separators -> (reverse (ygg.add-token S Acc))
  (@s C Rest) S Acc Separators -> (ygg.tokens Rest "" (ygg.add-token S Acc) Separators)
    where (element? C Separators)
  (@s C Rest) S Acc Separators -> (ygg.tokens Rest (cn S C) Acc Separators))

(define ygg.image-reads
  ["ok" | Names] -> (map (fn intern) Names)
  _ -> (simple-error "invalid --port-reads symbol"))

(define ygg.execute
  Request -> (let Run (value *ygg-run*) (Run (value *ygg-checked*) Request)))
