\\ Certificate experiment for bootScript's total literal command language.
\\ Tail demand is reconstructed by replay. No KLambda decoder is assumed.
(define yl.plan
  [] Out -> [Out [] []]
  [[read K] | Rest] Out -> (yl.read K (yl.plan Rest Out))
  [[write K V] | Rest] Out -> (yl.write K V (yl.plan Rest Out)))

(define yl.read
  K [Live Code Steps] -> [[K | Live] [[read K] | Code] [observe | Steps]])

(define yl.write
  K V [Live Code Steps] ->
    (if (element? K Live)
        [(remove K Live) [[write K V] | Code] [keep | Steps]]
        [Live Code [drop | Steps]]))

\\ Independent forward check of the proposed decisions. A drop requires
\\ the next access to overwrite the cell, or an unobserved final cell.
(define yl.dead
  K [] Out -> (not (element? K Out))
  K [[read K] | _] _ -> false
  K [[write K _] | _] _ -> true
  K [_ | Rest] Out -> (yl.dead K Rest Out))

(define yl.check
  [] [] [] _ -> true
  [[read K] | T] [[read K] | R] [observe | S] Out -> (yl.check T R S Out)
  [[write K V] | T] [[write K V] | R] [keep | S] Out -> (yl.check T R S Out)
  [[write K _] | T] R [drop | S] Out -> (and (yl.dead K T Out) (yl.check T R S Out))
  _ _ _ _ -> false)

(define yl.nat
  X -> (and (integer? X) (>= X 0)))

(define yl.valid
  [] -> true
  [[read K] | T] -> (and (yl.nat K) (yl.valid T))
  [[write K V] | T] -> (and (yl.nat K) (and (yl.nat V) (yl.valid T)))
  _ -> false)

(define yl.replay
  Full Reduced Steps Out -> (and (yl.valid Full)
    (and (yl.outputs Out) (yl.check Full Reduced Steps Out))))

(define yl.outputs
  [] -> true
  [K | Ks] -> (and (yl.nat K) (yl.outputs Ks))
  _ -> false)
