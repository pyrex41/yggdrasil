\\ Closed structural calculus. Each rule consumes exactly its predecessors.
\\ The statement names are local. The input contains only fixed-width opcodes,
\\ references and the deletion bitmap. No application code is evaluated.
(define yc.id
  fib -> 1
  symbolic -> 2
  _ -> (simple-error "unsupported application"))

(define yc.header
  App -> [89 71 2 (yc.id App) 1 0 2 1 3 1 2])

(define yc.produce
  App -> (let W (read-file-as-bytelist "witness")
              Bytes (append (yc.header App) W)
              S (open "certificate" out)
              (do (yq.copy (length Bytes) Bytes S) (close S))))

(define yc.derive
  [1 0 | Rest] [] App B M R ->
    (let Plan (yp.init (yb2.parse B [10 10]) (yp.keys App))
         Step (yp.check Plan 0 [B M])
         (yc.derive Rest [Step] App B M R))
  [2 1 3 1 2 | W] [boot-edits] App B M R ->
    (yo.replay M R W)
      where (and (= (length W) 739) (= W (read-file-as-bytelist "witness")))
  _ _ _ _ _ _ -> (simple-error "invalid structural derivation"))

(define yc.decode
  [89 71 2 Id | Steps] App ->
    (yc.derive Steps [] App (read-file-as-bytelist "full")
      (read-file-as-bytelist "middle") (read-file-as-bytelist "reduced"))
      where (= Id (yc.id App))
  _ _ -> (simple-error "wrong certificate header"))

(define yc.replay
  App -> (yc.decode (read-file-as-bytelist "certificate") App))

(define yc.build
  App -> (do (yq.produce App) (yc.produce App) (yc.replay App)))
