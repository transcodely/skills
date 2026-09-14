# Transcodely skills

Agent instructions for the [Transcodely](https://www.transcodely.com) video API:
what the wire format is, what the enums are, which errors mean "retry" and which
mean "stop", and runnable snippets for the handful of things people actually ask
for.

One skill lives here, `transcodely/`.

## Install

```bash
npx skills add transcodely/skills
```

That drops `transcodely/` into your agent's skills directory. If your agent
reads skills from somewhere else, copy the directory there — it is plain
markdown with no build step:

```bash
git clone https://github.com/transcodely/skills
cp -r skills/transcodely ~/.claude/skills/
```

## What is in it

| Path | What it is |
|---|---|
| [`transcodely/SKILL.md`](transcodely/SKILL.md) | The instruction file. Every claim carries a footnote pointing at the doc page or proto that proves it. |
| [`transcodely/reference/errors.md`](transcodely/reference/errors.md) | **Generated.** Every `error-code` on the wire with its Connect code, HTTP status, retry answer and remedy, plus the whole job-failure vocabulary. |
| [`transcodely/reference/snippets/`](transcodely/reference/snippets/) | curl, JavaScript and Python for six tasks: create a hosted video from a URL, transcode into your own bucket, wait for a job, read an output's measurement report, list ingest rules, verify a webhook signature. |

## Why the error reference is generated

Hand-written error tables rot. This one is produced by a program in the API
repository (`cmd/errors-export`) that walks the same switch the server uses to
stamp the `error-code` header and runs each sentinel through the real error
mapper, so the Connect code and HTTP status in the table are what the server
actually answers rather than what somebody remembered. A test in that repo fails
if a new code reaches the wire without a remedy written for it.

The header of the generated file names the API commit it came from.

Regenerate it against a local `transcodely/api` checkout:

```bash
make errors API_REPO=/path/to/api      # rewrite the file
make errors-check API_REPO=/path/to/api # fail if it is out of date
```

## Checks

```bash
make check            # everything CI runs
make check-snippets   # bash -n / shellcheck, node --check, python -m py_compile
make check-links      # relative links resolve; absolute links answer
```

The snippet check is a syntax gate. It proves the files still parse; it does not
call the API and needs no key. What keeps the snippets *correct* is that each
one was written against the SDK source and the protos rather than from memory —
see the footnotes in `SKILL.md`.

## Contributing

Corrections welcome, especially "this no longer matches the API". Two rules:

1. **Do not edit `transcodely/reference/errors.md`.** It is generated. Fix the
   catalog in the API repository and regenerate.
2. **Every factual claim in `SKILL.md` needs a footnote** pointing at the page,
   proto or source file that proves it. A claim nobody can check is a claim that
   will be wrong in six months.

## Licence

MIT. See [LICENSE](LICENSE).
