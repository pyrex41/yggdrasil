\\ Render versions.json once for both launchers. JSON object field order
\\ is irrelevant. Numeric components compare by value, labels by text.
(define catalog.field
  Key [_ | Fields] -> (catalog.find Key Fields))

(define catalog.find
  Key [[Key X] | _] -> X
  Key [_ | More] -> (catalog.find Key More)
  Key [] -> (error "missing catalog key ~A" Key))

(define catalog.lex
  _ "" -> false
  "" _ -> true
  (@s C X) (@s C Y) -> (catalog.lex X Y)
  X Y -> (< (string->n X) (string->n Y)))

(define catalog.parts
  "" Part -> [Part]
  (@s "." X) Part -> [Part | (catalog.parts X "")]
  (@s C X) Part -> (catalog.parts X (cn Part C)))

(define catalog.decimal
  "" N -> N
  (@s C X) N -> (let D (- (string->n C) 48)
                  (if (and (>= D 0) (< D 10))
                      (catalog.decimal X (+ (* N 10) D)) label)))

(define catalog.before
  _ [] -> false
  [] _ -> true
  [X | Xs] [X | Ys] -> (catalog.before Xs Ys)
  [X | Xs] [Y | Ys] ->
   (let A (catalog.decimal X 0) B (catalog.decimal Y 0)
        (cond ((or (= A label) (= B label)) (catalog.lex X Y))
              ((= A B) (catalog.before Xs Ys))
              (true (< A B)))))

(define catalog.insert
  X [] -> [X]
  [K V] [[H W] | Rest] -> [[K V] [H W] | Rest]
    where (catalog.before (catalog.parts K "") (catalog.parts H ""))
  X [Y | Ys] -> [Y | (catalog.insert X Ys)])

(define catalog.order
  [] -> []
  [X | Xs] -> (catalog.insert X (catalog.order Xs)))

(define catalog.release
  K Host Repo [R Info] -> [(make-string "~A ~A (~A)" Host R Repo)]
     where (= K (catalog.field "kernel" Info))
  _ _ _ _ -> [])

(define catalog.host
  K [Name Entry] -> (mapcan (catalog.release K Name (catalog.field "repo" Entry))
       (catalog.order (tl (catalog.field "releases" Entry)))))

(define catalog.join
  [] -> ""
  [S] -> S
  [S | More] -> (cn S (cn ", " (catalog.join More))))

(define catalog.rows
  _ _ [] -> ""
  Default Hosts [[K _] | More] ->
    (let Mark (if (= K Default) " (default)" "")
         Ports (catalog.join (mapcan (catalog.host K) Hosts))
         (cn (make-string "~A~A  hosts: ~A~%" K Mark Ports)
             (catalog.rows Default Hosts More))))

(define catalog.render
  Data -> (catalog.rows (catalog.field "default_kernel" Data)
                        (catalog.order (tl (catalog.field "hosts" Data)))
                        (catalog.order (tl (catalog.field "kernels" Data)))))

(write-to-file "kernels.txt" (catalog.render (json.parse (read-file-as-string "versions.json") [])))
