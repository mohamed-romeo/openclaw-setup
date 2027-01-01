# skills/ — workspace skills (highest precedence)

This folder is OpenClaw's **workspace skills** location: the highest-precedence skill location for the
workspace, ahead of project agent skills, personal agent skills, the managed `~/.openclaw/skills`, bundled
skills, and `skills.load.extraDirs`, when names collide. Source (accessed 2026-12-12):
https://docs.openclaw.ai/concepts/agent-workspace and the workspace layout section of
https://docs.openclaw.ai/llms-full.txt.

Discovery is upstream behaviour, not ours: at startup the loader reads each skill's `name` and
`description` only; the full `SKILL.md` loads when a task matches the description (progressive disclosure,
https://agentskills.io/). `openclaw skills lint` reports a skill whose referenced files are missing.

## A skill folder

```
skills/<name>/
  SKILL.md          required: frontmatter with name + description, then the instructions
  references/       optional: documents the SKILL.md points at
  scripts/          optional: executable code — see the rule below
  assets/           optional: templates
```

## Registry entry (skills/manifest.json)

Every skill in this folder gets exactly one entry. Fields are enforced by `scripts/brain-check.sh`:

| Field | Type | Meaning |
|---|---|---|
| `name` | string | matches the folder name and the `name` in `SKILL.md` |
| `path` | string | `skills/<name>` |
| `status` | `quarantine` \| `trial` \| `active` \| `retired` | only `active` is loadable-by-policy in this project |
| `source.type` | `local` \| `clawhub` \| `github` | where it came from |
| `source.url` | string | the exact page or repo, not a search result |
| `source.license` | string | e.g. `MIT-0`; `unknown` is allowed but blocks `active` |
| `source.version` | string | the version or commit |
| `source.audit` | string | ClawHub audit status when applicable, else `none` |
| `source.accessed` | `YYYY-MM-DD` | when the source was read |
| `capabilities` | object | `{scripts: bool, network: bool, writes: bool}` — what the skill can do |
| `trial` | object \| null | `{task_id, result, at}` once it has been tried |
| `why` | string | one line: what it is for |

## The rules

1. **A skill is instructions, not permission.** Installing one changes what the agent knows, never what it
   may do. Tool policy and the sandbox still decide every call (`docs/LEARNING_LOOP.md` §1).

2. **No skill with `scripts/` becomes `active`** until every script has been read and the owner approved
   running it.

3. **Nothing becomes `active` without a trial.** A skill is `quarantine` → `trial` → `active` or `retired`,
   and the trial result is recorded by `scripts/brain-trial.sh`.

4. **Removal is one commit:** delete the folder, delete the entry. No leftovers.
5. **An update is a new artifact.** A new version is re-audited and re-tried; the old yes does not carry over.
