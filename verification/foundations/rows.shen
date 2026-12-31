\\ Finite strings only. The environment supplies roots separately.
(define yd.names
  [] -> true
  [F | Fs] -> (and (string? F) (yd.names Fs))
  _ -> false)

(define yd.keys
  [] Seen -> Seen
  [[F Body] | Rows] Seen ->
    (yd.keys Rows [F | Seen]) where (and (string? F)
      (and (not (element? F Seen)) (yd.names Body)))
  _ _ -> (simple-error "duplicate or malformed row"))

(define yd.subset
  [] _ -> true
  [F | T] K -> (and (element? F K) (yd.subset T K))
  _ _ -> false)

(define yd.align
  [] [] [] _ -> true
  [[F B] | Fs] [[F B] | Rs] Ds K ->
    (and (yd.subset B K) (yd.align Fs Rs Ds K))
  [[F _] | Fs] Rs [F | Ds] K ->
    (and (not (element? F K)) (yd.align Fs Rs Ds K))
  _ _ _ _ -> false)

(define yd.check
  Full Reduced Drop Boot App Callbacks ->
    (let All (yd.keys Full [])
         K (yd.keys Reduced [])
      (and (yd.subset Boot K)
        (and (yd.subset App K)
          (and (yd.subset Callbacks K)
               (yd.align Full Reduced Drop K))))))
