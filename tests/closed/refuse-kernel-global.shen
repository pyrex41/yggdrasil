\\ expect: top: global: *maximum-print-sequence-size*
(set *maximum-print-sequence-size* 2)
(output "~A~%" [1 2 3])
