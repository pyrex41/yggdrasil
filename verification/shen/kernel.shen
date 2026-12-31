(define yh.assoc-pair
  _ [] -> []
  K [[K V] | _] -> [K V]
  K [_ | Xs] -> (yh.assoc-pair K Xs))

(define yh.some?
  _ [] -> false
  P [X | Xs] -> (if (P X) true (yh.some? P Xs)))

(define yh.filter-list
  _ [] -> []
  P [X | Xs] -> (if (P X) [X | (yh.filter-list P Xs)] (yh.filter-list P Xs)))

(define yh.union-list
  [] Ys -> Ys
  [X | Xs] Ys -> (if (element? X Ys) (yh.union-list Xs Ys) [X | (yh.union-list Xs Ys)]))

(define yh.remove-item
  _ [] -> []
  X [X | Xs] -> (yh.remove-item X Xs)
  X [Y | Xs] -> [Y | (yh.remove-item X Xs)])

(define yh.fvars
  [var N Ty] -> [[var N Ty]]
  [const _ _] -> []
  [app F X] -> (yh.union-list (yh.fvars F) (yh.fvars X))
  [abs N Ty B] -> (yh.remove-item [var N Ty] (yh.fvars B)))

(define yh.fvars-list
  [] -> []
  [T | Ts] -> (yh.union-list (yh.fvars T) (yh.fvars-list Ts)))

(define yh.fresh-name
  N Avoid ->
    (let Cand (intern (cn (str N) "_p"))
      (if (yh.some? (/. V (= (hd (tl V)) Cand)) Avoid)
          (yh.fresh-name Cand Avoid)
          Cand)))

(define yh.subst-range-fvars
  [] -> []
  [[_ Tm] | Rest] -> (yh.union-list (yh.fvars Tm) (yh.subst-range-fvars Rest)))

(define yh.subst-term
  Sub [var N Ty] ->
    (let Hit (yh.assoc-pair [var N Ty] Sub)
      (if (empty? Hit) [var N Ty] (hd (tl Hit))))
  _ [const N Ty] -> [const N Ty]
  Sub [app F X] -> [app (yh.subst-term Sub F) (yh.subst-term Sub X)]
  Sub [abs N Ty B] ->
    (let Filtered (yh.filter-list (/. P (not (= (hd P) [var N Ty]))) Sub)
      (if (empty? Filtered)
          [abs N Ty B]
          (let FreeInRange (yh.subst-range-fvars Filtered)
            (if (element? [var N Ty] FreeInRange)
                \\ A replacement must not immediately substitute the renamed binder.
                (let Avoid (yh.union-list (map (fn hd) Filtered)
                                          (yh.union-list FreeInRange (yh.fvars B)))
                     N2 (yh.fresh-name N Avoid)
                     B2 (yh.subst-term [[[var N Ty] [var N2 Ty]]] B)
                  [abs N2 Ty (yh.subst-term Filtered B2)])
                [abs N Ty (yh.subst-term Filtered B)])))))

(define yh.alpha-lookup
  [] V1 V2 -> (= V1 V2)
  [[B1 B2] | Rest] V1 V2 ->
    (cases (= V1 B1) (= V2 B2)
           (= V2 B2) false
           true (yh.alpha-lookup Rest V1 V2)))

(define yh.alpha-eq-env?
  Env [var N1 T1] [var N2 T2] ->
    (yh.alpha-lookup Env [var N1 T1] [var N2 T2])
  _ [const N1 T1] [const N2 T2] -> (and (= N1 N2) (= T1 T2))
  Env [app F1 X1] [app F2 X2] ->
    (and (yh.alpha-eq-env? Env F1 F2)
         (yh.alpha-eq-env? Env X1 X2))
  Env [abs N1 T1 B1] [abs N2 T2 B2] ->
    (and (= T1 T2)
         (yh.alpha-eq-env? [[[var N1 T1] [var N2 T2]] | Env] B1 B2))
  _ _ _ -> false)

(define yh.alpha-eq?
  T1 T2 -> (yh.alpha-eq-env? [] T1 T2))

(define yh.type?
  bool -> true
  ind -> true
  [fun A B] -> (and (yh.type? A) (yh.type? B))
  _ -> false)

(define yh.type-of
  [var N T] -> T where (and (symbol? N) (yh.type? T))
  [abs N T B] -> [fun T (yh.type-of B)] where (and (symbol? N) (yh.type? T))
  [app F X] -> (yh.range (yh.type-of F) (yh.type-of X))
  _ -> (simple-error "invalid term"))

(define yh.range
  [fun A B] A -> B
  _ _ -> (simple-error "domain mismatch"))

(define yh.checked
  [L R] -> [L R] where (= (yh.type-of L) (yh.type-of R))
  _ -> (simple-error "ill-typed equation"))

(define yh.ref
  0 [H | _] -> H
  I [_ | T] -> (yh.ref (- I 1) T) where (and (number? I) (and (integer? I) (> I 0)))
  _ _ -> (simple-error "bad backward reference"))

(define yh.compose
  [A B] [C D] -> [A D] where (yh.alpha-eq? B C)
  _ _ -> (simple-error "transitivity mismatch"))

(define yh.cong
  [F G] [X Y] -> [[app F X] [app G Y]])

(define yh.abstract
  N T [X Y] -> [[abs N T X] [abs N T Y]])

(define yh.step
  [refl X] _ -> [X X]
  [trans I J] Tab -> (yh.compose (yh.ref I Tab) (yh.ref J Tab))
  [cong I J] Tab -> (yh.cong (yh.ref I Tab) (yh.ref J Tab))
  [bind N T I] Tab -> (yh.abstract N T (yh.ref I Tab))
  [beta [app [abs N T B] X]] _ ->
    (let L [app [abs N T B] X]
         Ty (yh.type-of L)
      [L (yh.subst-term [[[var N T] X]] B)])
  _ _ -> (simple-error "unsupported inference"))

(define yh.matches
  [A B] [C D] -> (and (yh.alpha-eq? A C) (yh.alpha-eq? B D)))

(define yh.walk
  [] [H | _] G -> true where (yh.matches H G)
  [S | Ss] Tab G -> (yh.walk Ss [(yh.checked (yh.step S Tab)) | Tab] G)
  _ _ _ -> (simple-error "missing or wrong final theorem"))

(define yh.replay
  Steps Goal -> (yh.walk Steps [] (yh.checked Goal)))
