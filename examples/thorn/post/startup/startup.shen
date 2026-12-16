(target "thorn-program.shen")
\\ Timing control. Keep the full search reachable, but stop immediately
\\ before it for a separate process launch and initialization measurement.
(replace-expressions thorn.program.main
  (match (thorn.program.run (value thorn.program.queries)))
  (with (if (element? "--startup" (value *argv*))
            (output "READY~%")
            (original-expression))))
