\\ Transform the private copy. The candidate policy is experimental.
(define yq.copy
  0 T S -> T
  N [B | T] S -> (do (write-byte B S) (yq.copy (- N 1) T S)))

(define yq.edits
  [] _ T S -> (yq.copy (length T) T S)
  [[A Z New] | Rest] P T S ->
    (let U (yq.copy (- A P) T S)
         (do (yq.copy (length New) New S)
             (yq.edits Rest Z (yo.skip (- Z A) U) S)))
    where (and (<= P A) (<= A Z)))

(define yq.select
  [] [] [] _ -> true
  [75 | W] [[_ N] | Rows] T S -> (yq.select W Rows (yq.copy N T S) S)
  [68 | W] [[_ N] | Rows] T S -> (yq.select W Rows (yo.skip N T) S))

(define yq.produce
  App -> (let B (read-file-as-bytelist "full")
              Plan (yp.init (yb2.parse B [10 10]) (yp.keys App))
              S (open "middle" out)
              Written (yq.edits Plan 0 B S)
              Closed (close S)
              M (read-file-as-bytelist "middle")
              W (read-file-as-bytelist "witness")
              Rows (yo.rows (yb2.parse M [10 10]) [])
              R (open "reduced" out)
              (do (yq.select W Rows M R) (close R) (yp.files App))))
