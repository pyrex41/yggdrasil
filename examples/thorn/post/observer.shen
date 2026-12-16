(define observed -> (if (cons? (value shen-jit.*free-prolog-vectors*)) [p a] [p b]))
(kb-> [[p a]])
(<-kb (observed))
