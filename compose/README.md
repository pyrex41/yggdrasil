# Diagnostic profile

From the repository root, run the following with shen-compose 0.4.0.

```sh
mkdir -p compose/generated
shen-compose --config compose/compose.shen --list
shen-compose --config compose/compose.shen
shen-compose --config compose/compose.shen --check
shen-compose --config compose/compose.shen --review-against .
```

The layer counts invocations of ygg.bootstrap-files using a diagnostic
global. The production source stays unchanged. The workflow verifies the
tool archive against tool.lock, regenerates twice, tests drift on a
modified source copy and observes the counter on a real bootstrap.
