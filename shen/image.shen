\\ Run at image creation with the verified kernel present. The executable
\\ carries both the parsed definitions and their dependency graph.
(set *ygg-image-code* (kernel-code))
(set *ygg-image-graph* (build-call-graph (value *ygg-image-code*)))

(define ygg.image-main
  -> (do (ygg.mapc (/. Row (put (hd Row) defp true)) (value *ygg-image-graph*))
         (ygg.image-run (ygg.cli-plan (tl (value *argv*))))))

(define ygg.image-run
  ["shake" F D] -> (yggdrasil.dispatch [shake [F] D false false []])
  ["shake" "--no-shake" F D] -> (yggdrasil.dispatch [shake [F] D true false []])
  ["shake" "--prune-init" F D] -> (yggdrasil.dispatch [shake [F] D false true []])
  ["facts" F D] -> (yggdrasil.dispatch [facts [F] D false false []])
  ["why" F] -> (yggdrasil.dispatch [why [F] "" false false []])
  ["why" "--trace" Target F] -> (yggdrasil.dispatch [why-trace [F] (intern Target) false false []])
  ["check" F] -> (if (= done (yggdrasil.dispatch [check [F] "" false false []]))
                     done (simple-error "typecheck failed"))
  _ -> (simple-error "unsupported image arguments"))
