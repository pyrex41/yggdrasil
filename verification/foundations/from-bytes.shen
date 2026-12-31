\\ direct-1. Reserved namespace excludes primitive and binder collisions.
(define yf.lower
  "" -> true
  S -> (let C (string->n S)
         (and (>= C 97) (and (<= C 122) (yf.lower (tlstr S))))))

(define yf.name
  "shen.initialise" -> "shen.initialise"
  (@s "y" "g" "." S) -> (cn "yg." S)
    where (and (not (= S "")) (yf.lower S))
  _ -> (yb2.fail))

(define yf.call
  [s _ _ [[a _ _ F]]] -> (yf.name F)
  _ -> (yb2.fail))

(define yf.body
  [a _ _ "true"] -> []
  [s _ _ [[a _ _ "do"] Call Rest]] -> [(yf.call Call) | (yf.body Rest)]
  _ -> (yb2.fail))

(define yf.row
  [s _ _ [[a _ _ "defun"] [a _ _ F] [s _ _ []] Body]] ->
    [(yf.name F) (yf.body Body)]
  _ -> (yb2.fail))

(define yf.drops
  [] _ -> []
  [[F _] | T] K -> (if (element? F K) (yf.drops T K) [F | (yf.drops T K)]))

(define yf.verify
  Full Reduced App ->
    (let B (map (/. X (yf.row X)) (yb2.parse Full [10 10]))
         R (map (/. X (yf.row X)) (yb2.parse Reduced [10 10]))
         Calls (map (/. X (yf.call X)) (yb2.parse App [10 10]))
         Drop (yf.drops B (yd.keys R []))
      (yd.check B R Drop ["shen.initialise"] Calls [])))
