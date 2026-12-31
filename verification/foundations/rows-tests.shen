(define yd.require
  true -> true
  _ -> (simple-error "unexpected direct admission"))

(define yd.test
  -> (let I ["init" ["live"]]
          L ["live" ["live"]]
          A ["a" ["b"]]
          B ["b" ["a"]]
          Bad ["live" ["live" "a"]]
          F [I A B L]
          R [I L]
          D ["a" "b"]
    (do (yd.require (yd.check F R D ["init"] ["live"] ["live"]))
        (yd.require (not (yd.check F R D ["a"] ["live"] [])))
        (yd.require (not (yd.check F R D ["init"] ["live"] ["b"])))
        (yd.require (not (yd.check [I A B Bad] [I Bad] D ["init"] ["live"] [])))
        (yd.require (not (yd.check F [L I] D ["init"] ["live"] [])))
        (yd.require (not (yd.check F [I Bad] D ["init"] ["live"] [])))
        (yd.require (not (yd.check F R ["b" "a"] ["init"] ["live"] [])))
        (yd.require (trap-error (do (yd.check [I I] [I] ["init"] [] [] []) false)
                                (/. E true)))
        (output "direct cycle controls passed~%"))))

(yd.test)
