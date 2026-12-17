(kb-> [[p a]])
(set saved-pool (value shen-jit.*free-prolog-vectors*))
(define observed -> (if (shen-jit.same? (value saved-pool) (value shen-jit.*free-prolog-vectors*)) [p a] [p b]))
(<-kb (observed))
