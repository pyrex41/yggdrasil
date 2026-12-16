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
         (ygg.image-run (ygg.cli-plan Args))))

(define ygg.style
  Style -> (set *ygg-eval-style* Style) where (element? Style ["sub" "positional"])
  Style -> (error "unsupported eval style ~A" Style))

(define ygg.image-run
  [Mode "--eval-style" Style | Args] -> (do (ygg.style Style) (ygg.image-run [Mode | Args]))
  [Mode (@s "--eval-style=" Style) | Args] -> (ygg.image-run [Mode "--eval-style" Style | Args])
  [Mode "--host" Host | Args] -> (do (set *ygg-host* Host) (ygg.image-run [Mode | Args]))
  [Mode (@s "--host=" Host) | Args] -> (ygg.image-run [Mode "--host" Host | Args])
  ["why" (@s "--trace=" Target) | Args] -> (ygg.image-run ["why" "--trace" Target | Args])
  ["why" "--trace" Target | Args] -> (ygg.image-run [[trace Target] | Args])
  [[trace _] (@s "--trace=" Target) | Args] -> (ygg.image-run [[trace Target] | Args])
  [[trace _] "--trace" Target | Args] -> (ygg.image-run [[trace Target] | Args])
  ["kernels"] -> (pr (value *ygg-image-kernels*) (stoutput))
  ["shake" | Args] -> (ygg.image-options shake Args false false [])
  ["facts" | Args] -> (ygg.image-options facts Args false false [])
  ["why" F] -> (ygg.execute [why [F] "" false false []])
  [[trace ""] F] -> (ygg.image-run ["why" F])
  [[trace Target] F] -> (ygg.execute [why-trace [F] (intern Target) false false []])
  ["check" F] -> (if (= done (ygg.execute [check [F] "" false false []]))
                     done (simple-error "typecheck failed"))
  _ -> (simple-error "unsupported image arguments"))

(define ygg.add-token
  "" Acc -> Acc
  S Acc -> [S | Acc])

(define ygg.spaces
  -> [" " (n->string 9) (n->string 10) (n->string 11) (n->string 12) (n->string 13)])

(define ygg.tokens
  "" S Acc Separators -> (reverse (ygg.add-token S Acc))
  (@s C Rest) S Acc Separators -> (ygg.tokens Rest "" (ygg.add-token S Acc) Separators)
    where (element? C Separators)
  (@s C Rest) S Acc Separators -> (ygg.tokens Rest (cn S C) Acc Separators))

(define ygg.image-reads
  Names -> (map (fn intern) Names) where (= [] (ygg.invalid-global Names))
  _ -> (simple-error "invalid --port-reads symbol"))

(define ygg.execute
  Request -> (let Run (value *ygg-run*) (Run (value *ygg-checked*) Request)))

(define ygg.image-options
  Mode ["--eval-style" Style | Xs] F P R ->
    (do (ygg.style Style) (ygg.image-options Mode Xs F P R))
  Mode [(@s "--eval-style=" Style) | Xs] F P R ->
    (do (ygg.style Style) (ygg.image-options Mode Xs F P R))
  Mode ["--host" Host | Xs] F P R -> (do (set *ygg-host* Host) (ygg.image-options Mode Xs F P R))
  Mode [(@s "--host=" Host) | Xs] F P R -> (ygg.image-options Mode ["--host" Host | Xs] F P R)
  shake [(@s "--kernel=" K) | Xs] F P R -> (ygg.image-options shake ["--kernel" K | Xs] F P R)
  Mode [(@s "--port-reads=" S) | Xs] F P R -> (ygg.image-options Mode ["--port-reads" S | Xs] F P R)
  shake ["--typecheck" | Xs] F P R ->
     (do (set *ygg-checked* true) (ygg.image-options shake Xs F P R))
  shake ["--no-shake" | Xs] _ P R -> (ygg.image-options shake Xs true P R)
  shake ["--prune-init" | Xs] F _ R -> (ygg.image-options shake Xs F true R)
  shake ["--kernel" K | Xs] F P R ->
     (if (= K (value *kernel-version*)) (ygg.image-options shake Xs F P R)
         (error "unsupported kernel ~A" K))
  Mode ["--port-reads" S | Xs] F P _ ->
     (ygg.image-options Mode Xs F P (ygg.image-reads (ygg.tokens S "" [] ["," | (ygg.spaces)])))
  _ [(@s "-" _) | _] _ _ _ -> (simple-error "unsupported image option")
  Mode [File Dir] F P R -> (ygg.execute [Mode [File] Dir F P R])
  _ _ _ _ _ -> (simple-error "expected input and output paths"))
