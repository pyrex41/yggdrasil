(target "yggdrasil.shen")

\\ Flatten the same leading literal loads as shake. Use the reader to
\\ recognize their boundary, then copy the remaining bytes verbatim.
\\ Reprinting parsed forms would lose comments and expand reader syntax.
(insert-before ygg.source-body ygg.strip-loads)
(define ygg.source-body
  [] Bytes _ -> Bytes
  Loads [] _ -> (simple-error "cannot locate the leading loads")
  Loads [41 | Bs] Prefix -> Bs
    where (trap-error (= Loads (read-from-string (cn Prefix ")"))) (/. E false))
  Loads [B | Bs] Prefix -> (ygg.source-body Loads Bs (cn Prefix (n->string B))))

(insert-before ygg.source-file ygg.strip-loads)
(define ygg.source-file
  File Sink ->
    (let Loads (ygg.leading-loads (read-file File))
         Bytes (ygg.source-body (map (/. Path [load Path]) Loads)
                                (read-file-as-bytelist File) "")
         (do (ygg.mapc (/. B (write-byte B Sink)) Bytes)
             (write-byte 10 Sink))))

(insert-before yggdrasil.source ygg.strip-loads)
(define yggdrasil.source
  Files Dest ->
    (let Order (ygg.expand-files Files)
         Sink (open Dest out)
         Write (trap-error (ygg.mapc (/. F (ygg.source-file F Sink)) Order)
                  (/. E (do (close Sink) (simple-error (error-to-string E)))))
         Close (close Sink)
         (output "yggdrasil-source: OK~%")))
