\\ Explicit frames [start reversed-children]. The lexer and node trace format
\\ are shared with bytes.shen. No input is interned or evaluated.
(define od.push
  [Term N T] [[A Kids] | Stack] D Rows ->
    (od.after T N [[A [Term | Kids]] | Stack] D Rows))

(define od.term
  [40 41 | T] N Stack D Rows ->
    (od.push [[s N (+ N 2) []] (+ N 2) T] Stack D Rows) where (< D 512)
  [40 | T] N Stack D Rows ->
    (od.term T (+ N 1) [[N []] | Stack] (+ D 1) Rows) where (< D 512)
  [34 | T] N Stack D Rows ->
    (od.push (yb2.quote T N (+ N 1)) Stack D Rows)
  T N Stack D Rows -> (od.push (yb2.atom T N N "") Stack D Rows))

(define od.after
  [32 | T] N Stack D Rows -> (od.term T (+ N 1) Stack D Rows)
  [41 10 10 | T] N [[A Kids]] 1 Rows ->
    (od.file T (+ N 3) [[s A (+ N 1) (reverse Kids)] | Rows])
  [41 | T] N [[A Kids] | Stack] D Rows ->
    (od.push [[s A (+ N 1) (reverse Kids)] (+ N 1) T] Stack (- D 1) Rows)
      where (> D 1)
  _ _ _ _ _ -> (yb2.fail))

(define od.file
  [] _ Rows -> (reverse Rows) where (not (empty? Rows))
  [40 41 10 10 | T] N Rows -> (od.file T (+ N 4) [[s N (+ N 2) []] | Rows])
  [40 | T] N Rows -> (od.term T (+ N 1) [[N []]] 1 Rows)
  _ _ _ -> (yb2.fail))

(define od.params
  [] Seen -> (length Seen)
  [[a _ _ P] | T] Seen -> (od.params T [P | Seen]) where (not (element? P Seen))
  _ _ -> (yb2.fail))

(define od.rows
  [] _ _ -> true
  [[s A B [[a _ _ "defun"] [a _ _ F] [s _ _ Ps] Body]] | T] Seen Mode ->
    (do (output "DEF ~A ~A ~A ~A~%" A B F (od.params Ps [])) (od.rows T [F | Seen] Mode))
      where (not (element? F Seen))
  [[s _ _ [[a _ _ "defun"] | _]] | _] _ _ -> (yb2.fail)
  [[s A B _] | T] Seen app -> (do (output "ENTRY ~A ~A~%" A B) (od.rows T Seen app))
  _ _ _ -> (yb2.fail))

(define od.decode
  Bytes Mode -> (let Rows (od.file Bytes 0 [])
                    (do (od.rows Rows [] Mode) (yb2.emit Rows) (output "COMPLETE~%")))
    where (<= (length Bytes) 400000)
  _ _ -> (yb2.fail))
