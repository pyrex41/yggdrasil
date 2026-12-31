\\ Canonical KL subset. Offsets count bytes. No reader, interning or eval.
(define yb2.fail
  -> (simple-error "outside canonical KL byte grammar"))

(define yb2.printable
  B -> (and (>= B 33) (and (<= B 126)
         (not (element? B [34 40 41 92])))))

(define yb2.atom
  [C | Cs] A N S -> (yb2.atom Cs A (+ N 1) (cn S (n->string C)))
    where (and (< (- N A) 256) (yb2.printable C))
  T A N S -> [[a A N S] N T] where (> N A)
  _ _ _ _ -> (yb2.fail))

(define yb2.quote
  [34 | T] A N -> [[q A (+ N 1)] (+ N 1) T]
  [C | T] A N -> (yb2.quote T A (+ N 1))
    where (or (element? C [10 16 17])
              (and (>= C 32) (and (<= C 126) (not (= C 92)))))
  _ _ _ -> (yb2.fail))

(define yb2.term
  [40 41 | T] N D -> [[s N (+ N 2) []] (+ N 2) T] where (< D 512)
  [40 | T] N D -> (yb2.more (yb2.term T (+ N 1) (+ D 1)) N D [])
    where (< D 512)
  [34 | T] N _ -> (yb2.quote T N (+ N 1))
  T N _ -> (yb2.atom T N N ""))

(define yb2.more
  [X N [41 | T]] A _ R -> [[s A (+ N 1) (reverse [X | R])] (+ N 1) T]
  [X N [32 | T]] A D R -> (yb2.more (yb2.term T (+ N 1) (+ D 1)) A D [X | R])
  _ _ _ _ -> (yb2.fail))

(define yb2.file
  [] _ [_ | _] R -> (reverse R)
  [40 | T] N Sep R -> (yb2.next (yb2.term [40 | T] N 0) Sep R)
  _ _ _ _ -> (yb2.fail))

(define yb2.next
  [X N [10 10 | T]] [10 10] R -> (yb2.file T (+ N 2) [10 10] [X | R])
  [X N [10 | T]] [10] R -> (yb2.file T (+ N 1) [10] [X | R])
  _ _ _ -> (yb2.fail))

(define yb2.parse
  Bytes Sep -> (yb2.file Bytes 0 Sep [])
    where (and (not (empty? Bytes)) (<= (length Bytes) 400000))
  _ _ -> (yb2.fail))

(define yb2.emit
  [] -> true
  [[s A B Kids] | T] -> (do (output "NODE s ~A ~A~%" A B)
                             (yb2.emit Kids) (yb2.emit T))
  [[a A B S] | T] -> (do (output "NODE a ~A ~A ~A~%" A B S) (yb2.emit T))
  [[q A B] | T] -> (do (output "NODE q ~A ~A~%" A B) (yb2.emit T)))

(define yb2.decode
  Path Sep -> (do (yb2.emit (yb2.parse (read-file-as-bytelist Path) Sep))
                  (output "COMPLETE~%")))
