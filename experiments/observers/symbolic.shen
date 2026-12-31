(define substitute
  [] -> []
  [red | Rest] -> [blue | (substitute Rest)]
  [X | Rest] -> [X | (substitute Rest)])

(output "~A~%" (substitute [red green red]))
