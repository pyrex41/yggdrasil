Run `python3 -B verification/ordered/check.py` with the prepared host.
The Shen stack parser shares byte classification, quoted-string scanning and
the trace emitter with foundations. The Python oracle compares every node
kind, atom spelling, span, definition name, arity and entry position on
both rebuilt chains. String payloads stay in the original byte spans.
The test does not establish a formal parser theorem or numeric interpretation.
