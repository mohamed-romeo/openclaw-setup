# plugins/ — plugin source owned by this repo

Plugins are code, not instructions. A native OpenClaw plugin ships `openclaw.plugin.json` with an inline
JSON Schema (`configSchema`, even if empty). Source (accessed 2026-12-12):
https://docs.openclaw.ai/cli/plugins and https://docs.openclaw.ai/cli/plugins/authoring.

## Lifecycle (upstream commands, not invented)

```bash
openclaw plugins init <id> --type tool|provider|feature --directory plugins/<id>
openclaw plugins validate --root plugins/<id>
openclaw plugins lint     --root plugins/<id>
openclaw plugins build    --root plugins/<id> --check
openclaw plugins install ./plugins/<id> --link --no-enable
openclaw plugins enable  <id> --accept-capabilities     # only after the owner approves the capability list
openclaw plugins disable <id>
openclaw plugins uninstall <id> --dry-run
```

`--link` keeps the source in this repo, so the plugin is versioned with everything else. `--no-enable`
means installing never grants capability; enabling is a separate, explicit step that prints the capability
list and needs `--accept-capabilities`.

## Registry entry (plugins/manifest.json)

| Field | Type | Meaning |
|---|---|---|
| `id` | string | the plugin id used by `openclaw plugins` |
| `path` | string | `plugins/<id>` |
| `status` | `draft` \| `validated` \| `installed` \| `enabled` \| `retired` | `enabled` needs an owner approval recorded in `docs/APPROVAL_GRANTS.md` |
| `capabilities` | object | what the plugin asks for: `{tools, providers, channels, network, filesystem}` |
| `owner_approval` | string \| null | approval id or date once granted |
| `why` | string | one line |

## Rules

1. A plugin that asks for a capability we did not plan for is a separate decision, not a detail.
2. `enabled` never happens in the same step as `installed`.
3. A plugin is retired by `disable` first, then `uninstall`, then deleting the folder — in that order.
