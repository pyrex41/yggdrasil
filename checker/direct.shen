\\ Model certificate = ordered list of retained numeric function identifiers.
\\ Rows are [Identifier Body]. Missing rows are never callable.
(define yc.nat?
  N -> (and (number? N) (and (integer? N) (>= N 0))))

(define yc.closed?
  arg _ -> true
  [lit N] _ -> (yc.nat? N)
  [call F A] Keep -> (and (element? F Keep) (yc.closed? A Keep))
  [zero C A B] Keep -> (and (yc.closed? C Keep)
                            (and (yc.closed? A Keep) (yc.closed? B Keep)))
  _ _ -> false)

(define yc.rows?
  [] _ -> true
  [[F Body] | Rest] Seen -> (and (yc.nat? F)
                                (and (not (element? F Seen))
                                     (yc.rows? Rest [F | Seen])))
  _ _ -> false)

(define yc.retained?
  [] _ [] _ -> true
  [[F Body] | Rest] Full [F | Fs] Keep ->
    (and (element? [F Body] Full)
         (and (yc.closed? Body Keep) (yc.retained? Rest Full Fs Keep)))
  _ _ _ _ -> false)

(define yc.accept?
  Full Reduced Root Keep ->
    (and (yc.rows? Full [])
         (and (yc.rows? Reduced [])
              (and (yc.retained? Reduced Full Keep Keep)
                   (yc.closed? Root Keep)))))
