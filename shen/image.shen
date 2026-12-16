\\ Run at image creation with the verified kernel present. The executable
\\ carries both the parsed definitions and their dependency graph.
(set *ygg-image-kernels* (read-file-as-string "kernels.txt"))
(set *ygg-image-code* (kernel-code))
(set *ygg-image-graph* (build-call-graph (value *ygg-image-code*)))

(define ygg.image-main
  -> (do (ygg.mapc (/. Row (put (hd Row) defp true)) (value *ygg-image-graph*))
         (ygg.image-run (ygg.cli-plan (tl (value *argv*))))))

(define ygg.image-run
  ["kernels"] -> (pr (value *ygg-image-kernels*) (stoutput))
  ["shake" | Args] -> (ygg.image-options shake Args false false [])
  ["facts" | Args] -> (ygg.image-options facts Args false false [])
  ["why" F] -> (yggdrasil.dispatch [why [F] "" false false []])
  ["why" "--trace" Target F] -> (yggdrasil.dispatch [why-trace [F] (intern Target) false false []])
  ["check" F] -> (if (= done (yggdrasil.dispatch [check [F] "" false false []]))
                     done (simple-error "typecheck failed"))
  _ -> (simple-error "unsupported image arguments"))

(define ygg.add-token
  "" Acc -> Acc
  S Acc -> [S | Acc])

(define ygg.tokens
  "" S Acc -> (reverse (ygg.add-token S Acc))
  (@s C Rest) S Acc -> (ygg.tokens Rest "" (ygg.add-token S Acc))
    where (element? C [" " "," (n->string 11) (n->string 12)])
  (@s C Rest) S Acc -> (ygg.tokens Rest (cn S C) Acc))

(define ygg.image-reads
  Names -> (map (fn intern) Names) where (= [] (ygg.invalid-global Names))
  _ -> (simple-error "invalid --port-reads symbol"))

(define ygg.image-options
  shake ["--no-shake" | Xs] _ P R -> (ygg.image-options shake Xs true P R)
  shake ["--prune-init" | Xs] F _ R -> (ygg.image-options shake Xs F true R)
  shake ["--kernel" K | Xs] F P R ->
     (if (= K (value *kernel-version*)) (ygg.image-options shake Xs F P R)
         (error "unsupported kernel ~A" K))
  Mode ["--port-reads" S | Xs] F P _ ->
     (ygg.image-options Mode Xs F P (ygg.image-reads (ygg.tokens S "" [])))
  _ [(@s "-" _) | _] _ _ _ -> (simple-error "unsupported image option")
  Mode [File Dir] F P R -> (yggdrasil.dispatch [Mode [File] Dir F P R])
  _ _ _ _ _ -> (simple-error "expected input and output paths"))
