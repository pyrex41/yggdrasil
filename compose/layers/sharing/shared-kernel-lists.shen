(target "yggdrasil.shen")

\\ Share only the snapshot's immutable lists. Never retain the temporary
\\ table or intern a program supplied by a caller. The fingerprint is
\\ only a bucket selector. Structural equality decides every match.
(replace-expressions kernel-code
  (match (ygg.unfold-init (mapcan (fn read-kl-file) (value *kernel*))))
  (with (ygg.share (original-expression))))
(replace-expressions build-call-graph
  (match (graph-rows Code))
  (with (ygg.share (original-expression))))

(insert-before ygg.pool-init kernel-code)
(define ygg.pool-init
  T 0 -> T
  T N -> (ygg.pool-init (address-> T (- N 1) []) (- N 1)))

(insert-before ygg.reduce-key kernel-code)
(define ygg.reduce-key
  N -> N where (< N 65521)
  N -> (ygg.reduce-key (- N 65521)))

(insert-before ygg.atom-key kernel-code)
(define ygg.atom-key
  "" N -> N
  (@s C Cs) N -> (ygg.atom-key Cs (ygg.reduce-key (+ (* 2 N) (string->n C)))))

(insert-before ygg.share-node kernel-code)
(define ygg.share-node
  [] _ -> (@p 0 [])
  [H | Tail] T ->
    (let A (ygg.share-node H T)
         B (ygg.share-node Tail T)
         Key (ygg.reduce-key (+ (* 2 (fst A)) (fst B)))
         Node [(snd A) | (snd B)]
         Bucket (<-address T Key)
         Found (assoc Node Bucket)
         (if (= Found [])
             (do (address-> T Key [[Node] | Bucket]) (@p Key Node))
             (@p Key (hd Found))))
  X _ -> (@p (ygg.atom-key (str X) 1) X))

(insert-before ygg.share kernel-code)
(define ygg.share
  Rows -> (let T (ygg.pool-init (absvector 65521) 65521)
               Shared (map (/. Row (snd (ygg.share-node Row T))) Rows)
               (if (= Rows Shared) Shared (simple-error "kernel sharing changed data"))))
