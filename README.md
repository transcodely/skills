# Transcodely skills

Agent instructions for the [Transcodely](https://www.transcodely.com) video API:
what the wire format is, what the enums are, which errors mean "retry" and which
mean "stop", and runnable snippets for the handful of things people actually ask
for.

One skill lives here, `skills/transcodely/`.

## Install

```bash
npx skills add transcodely/skills
```

That installs `transcodely/` into your agent's skills directory. If your agent
reads skills from somewhere else, copy the directory there. It is plain
markdown and JSON with no build step:

```bash
git clone https://github.com/transcodely/skills
cp -r skills/skills/transcodely ~/.claude/skills/
```

## What is in it

| Path | What it is |
|---|---|
| [`skills/transcodely/SKILL.md`](skills/transcodely/SKILL.md) | The instruction file. Every claim carries a footnote pointing at the doc page, proto or source file that proves it. |
| [`skills/transcodely/reference/errors.md`](skills/transcodely/reference/errors.md) | **Generated.** Every `error-code` on the wire with its Connect code, HTTP status, retry answer and remedy, plus the whole job-failure vocabulary. |
| [`skills/transcodely/reference/mcp-tools.json`](skills/transcodely/reference/mcp-tools.json) | **Generated.** The hosted MCP server's own tool export: names, descriptions, input schemas and annotations. |
| [`skills/transcodely/reference/snippets/`](skills/transcodely/reference/snippets/) | curl, JavaScript and Python for six tasks: create a hosted video from a URL, transcode into your own bucket, wait for a job, read an output's measurement report, list ingest rules, verify a webhook signature. |

## Why two files are generated

Hand-written tables rot. The error reference is produced by a program in the API
repository (`cmd/errors-export`) that walks the same switch the server uses to
stamp the `error-code` header and runs each sentinel through the real error
mapper. The Connect code in the table is therefore what the server actually
answers rather than what somebody remembered, and a test in that repository
fails if a new code reaches the wire without a remedy written for it. The MCP
tool export is the server's own `--dump-tools` output, and `make
check-mcp-tools` fails if `SKILL.md`'s tool table disagrees with it.

The header of `errors.md` names the API commit it came from.

Regenerate both against a clean `transcodely/api` checkout:

```bash
make errors API_REPO=/path/to/api            # rewrite errors.md
make mcp-tools API_REPO=/path/to/api         # rewrite mcp-tools.json
make errors-check mcp-tools-check API_REPO=/path/to/api  # fail if either is stale
```

## Checks

```bash
make check        # offline: snippet syntax, MCP table, relative links
make check-sdk    # type-check the JS/Python snippets against the published SDKs
make check-links  # also fetch absolute links
```

`check-snippets` is a syntax gate: shellcheck, `node --check` and
`py_compile`. `check-sdk` installs the SDK version every snippet header names
from npm and PyPI and runs `tsc --checkJs` and `mypy` over the snippets, so a
snippet that calls a method or field the published package does not have
fails. Neither calls the API or needs a key. CI also runs the two
generated-file drift checks where it has access to the API repository.

## Contributing

Corrections welcome, especially "this no longer matches the API". Two rules:

1. **Do not edit the generated files.** Fix the catalog or the tool in the API
   repository and regenerate.
2. **Every factual claim in `SKILL.md` needs a footnote** pointing at the page,
   proto or source file that proves it. A claim nobody can check is a claim that
   will be wrong in six months.

## Licence

MIT. See [LICENSE](LICENSE).
