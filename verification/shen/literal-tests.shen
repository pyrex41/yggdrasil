(define yl.test
  -> (let Full [[write 1 7] [write 2 5] [write 1 8] [read 1]]
          Reduced [[write 1 8] [read 1]]
          Steps [drop drop keep observe]
          Planned (yl.plan Full [1])
       (if (and (= Planned [[] Reduced Steps])
            (and (yl.replay Full Reduced Steps [1])
            (and (not (yl.replay Full Reduced Steps [2]))
            (and (not (yl.replay Full [[read 1]] [drop drop drop observe] []))
            (and (not (yl.replay [[write 1 7] [read 1] [write 1 8]]
                      [[read 1] [write 1 8]] [drop observe keep] [1]))
                 (not (yl.replay [[write 1 [call f]]] [] [drop] [])))))))
        (output "literal replay passed~%")
        (simple-error "literal replay regression"))))
(yl.test)
