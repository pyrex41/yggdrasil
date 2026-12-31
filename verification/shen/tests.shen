(define yt.assert
  true -> true
  _ -> (simple-error "unexpected verdict"))

(define yt.reject
  Steps G -> (yt.assert (trap-error (do (yh.replay Steps G) false) (/. E true))))

(define yt.repeat
  0 S -> []
  N S -> [S | (yt.repeat (- N 1) S)])

(define yt.test
  -> (let X [var x ind]
          Y [var y ind]
          F [var f [fun ind ind]]
          R [app [abs z ind [var z ind]] X]
          S [[refl F] [beta R] [cong 1 0]]
          G [[app F R] [app F X]]
          B [app [abs x ind [abs y ind X]] Y]
          Shadow [app [abs x_p ind [abs x ind X]] X]
          ShadowProof [[beta Shadow] [bind x ind 0]]
          Id [[refl X]]
       (do (yt.assert (yh.replay S G))
           (yt.assert (yh.replay [[beta B]] [B [abs z ind Y]]))
           (yt.reject [[beta B]] [B [abs y ind Y]])
           (yt.reject ShadowProof [[abs x ind Shadow] [abs x ind [abs z ind X]]])
           (yt.assert (yh.replay ShadowProof
                       [[abs x ind Shadow] [abs x ind [abs z ind [var z ind]]]]))
           (yt.reject [[refl [app F [var x bool]]]] [X X])
           (yt.reject [[refl [var x bogus]]] [X X])
           (yt.reject [[refl X]] [X [var x bool]])
           (yt.reject [[refl X] [refl Y] [trans 1 0]] [X X])
           (yt.reject [[define x x]] [X X])
           (yt.reject [[induction X]] [X X])
           (yt.reject [[yh.replay Id [X X]]] [X X])
           (yt.reject [[trans 0 0]] [X X])
           (yt.reject [[refl X] [trans -1 0]] [X X])
           (yt.assert (yh.replay [[beta R] [refl X] [trans 1 0] [bind x ind 0]]
                                 [[abs x ind R] [abs y ind Y]]))
           (yt.reject (append (yt.repeat 128 [refl X]) [[refl Y]]) [X X])
           (yt.reject [[refl X] [trans 0 0.5]] [X X])
           (yt.reject [[refl X] [bind x ind 0]] [[abs y ind X] [abs y ind X]])
           (yt.reject (append S [[refl X]]) G)
           (yt.reject S [[app F R] [app F Y]])
           (yt.assert (trap-error (do (yt.reject Id [X X]) false) (/. E true)))
           (output "congruence ~S premises []~%" G))))

(yt.test)
