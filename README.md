# tomlcheck

`tomlcheck` checks TOML files for duplicate keys before a config loader accepts them.

```sh
bin/tomlcheck examples/service.toml
```

```text
ok examples/service.toml
```

Scan a tree and fail on duplicate table headers too:

```sh
bin/tomlcheck --strict config/
```

## How it works

The scanner reads one file at a time, strips comments, tracks the active table, and keeps a set of keys per table. Array tables get their own instance index, so repeated `[[routes]]` blocks are allowed. A duplicate key exits non-zero; `--strict` also rejects repeated `[table]` headers.

Paths can be files or directories. Directories are walked for `*.toml` files with `find`.

## Options

| Flag | Effect |
| --- | --- |
| `--strict` | fail on duplicate table headers |
| `--quiet` | hide `ok` lines |
| `--config FILE` | read simple YAML settings |
| `--version` | print the version |
| `-h`, `--help` | show usage |

The sample `tomlcheck.yml` supports `strict: true|false` and an `ignore:` list of shell glob patterns.

## Output format

Clean files print one line:

```text
ok examples/service.toml
```

Problems go to stderr and set exit code 1:

```text
examples/broken.toml:4: duplicate key service.name
```

Exit codes: `0` clean, `1` validation failure, `2` usage or config error.

## Project layout

```text
bin/tomlcheck       CLI entrypoint
lib/check.sh        scanner and config loader
tests/run.sh        regression tests
tomlcheck.yml       sample config
examples/service.toml
```

## Development & Tests

```sh
bash -n bin/tomlcheck lib/check.sh tests/run.sh
tests/run.sh
```

The test suite builds temporary TOML fixtures, checks duplicate keys, strict table handling, quiet mode, and config ignores.

## Limitations & License

This is a syntax-adjacent checker, not a full TOML parser. It does not validate value types or inline table structure. Quoted keys are compared as written. MIT licensed; see `LICENSE`.
