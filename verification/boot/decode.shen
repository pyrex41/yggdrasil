\\ Canonical ASCII writer only. Input already bound to a trusted reference.
\\ Positions are zero-based half-open byte offsets. No application is run.
(define yb.end
  [34 | T] N D Q -> (yb.end T (+ N 1) D (not Q))
  [40 | T] N D false -> (yb.end T (+ N 1) (+ D 1) false)
  [41 | T] N 1 false -> [(+ N 1) T]
  [41 | T] N D false -> (yb.end T (+ N 1) (- D 1) false)
  [_ | T] N D Q -> (yb.end T (+ N 1) D Q))

(define yb.skip
  [10 10 | T] N [[defun _ _ _] | Fs] -> (yb.skip-row (yb.end T (+ N 2) 0 false) Fs)
    where (not (empty? Fs))
  [10 10 40 100 101 102 117 110 32 115 104 101 110 46 105 110 105 116 105 97 108 105 115 101 32 40 41 32 | T]
    N [[defun shen.initialise [] Body]] -> (yb.walk T (+ N 28) Body 1))

(define yb.skip-row
  [N T] Fs -> (yb.skip T N Fs))

(define yb.class
  [set K V] -> (make-string "write ~A ~A" K V)
    where (and (symbol? K) (and (not (variable? K)) (and (number? V) (yl.nat V))))
  [value K] -> (make-string "read ~A" K)
    where (and (symbol? K) (not (variable? K)))
  _ -> "opaque")

(define yb.walk
  [40 100 111 32 | T] N [do A B] D ->
    (yb.next (yb.end T (+ N 4) 0 false) (+ N 4) A B D)
  T N A D -> (yb.last (yb.end T N 0 false) N A D))

(define yb.next
  [E [32 | T]] N A B D -> (do (output "SPAN ~A ~A ~A~%" N E (yb.class A))
                               (yb.walk T (+ E 1) B (+ D 1))))

(define yb.last
  [E T] N A D -> (do (output "SPAN ~A ~A ~A~%" N E (yb.class A)) (yb.close T D)))

(define yb.close
  [10 10] 0 -> done
  [41 | T] D -> (yb.close T (- D 1)))

(define yb.bundle
  User -> (let M (read-file "yggdrasil.manifest")
               U (read-file User)
               K (read-file "kernel.kl")
            (if (and (= (hd (tl (tl (tl (tl M))))) ["user" User])
                     (not (empty? U)))
                (yb.skip [10 10 | (read-file-as-bytelist "kernel.kl")] -2 K)
                (simple-error "bad bundle"))))

\\ The witness language admits exactly one adjacent overwrite, with
\\ its final value demanded. The caller checks the only permitted slot.
(define yb.propose
  [[write K X] [write K Y]] ->
    (yb.emit (yl.plan [[write 0 X] [write 0 Y]] [0])))

(define yb.emit
  [[] [[write 0 _]] [A B]] -> (output "PLAN ~A ~A~%" A B))

(define yb.verify
  [[write K X] [write K Y]] Steps ->
    (if (yl.replay [[write 0 X] [write 0 Y]] [[write 0 Y]] Steps [0])
        (output "ACCEPT~%")
        (output "REFUSE~%")))
