(define yc.test
  Expected Full Reduced Keep ->
    (if (= Expected (yc.accept? Full Reduced [call 1 arg] Keep))
        true (simple-error "unexpected certificate disposition")))

(let Full [[1 [call 2 arg]] [2 [zero arg [lit 7] [call 1 arg]]] [3 arg]]
     Good [[1 [call 2 arg]] [2 [zero arg [lit 7] [call 1 arg]]]]
     (do (yc.test true Full Full [1 2 3])
         (yc.test true Full Good [1 2])
         (yc.test false Full Good [2 1])
         (yc.test false Full [[1 [call 2 arg]]] [1])
         (yc.test false Full [[1 [lit 8]]] [1])
         (yc.test false Full [] [])
         (yc.test false [[1 arg] [1 arg]] [[1 arg]] [1])
         (yc.test false [[1 [eval arg]]] [[1 [eval arg]]] [1])
         (output "direct checker tests passed~%")))
