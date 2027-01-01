# Model and provider options

- Document ID: MODELS-1.0
- Written 2026-12-11. Every id, URL and price below was read from an official page that day. Provider catalogs and prices change; re-check before relying on them.
- Companion docs: `docs/FREE_PROVIDER_OPTIONS.md` (the zero-budget analysis), `docs/DECISION_RUNTIME.md` (which runtime we run).

## 1. The catalog

| Provider | Model ref | Cost | Context | Tool calling | Status here |
|---|---|---|---|---|---|
| Google (Gemini) | `google/gemini-4-hydrogen` | free tier, $0 | 1M | yes | **default for zero budget** |
| Groq | `groq/openai/gpt-oss-120b` | free tier, small limits | 131,072 | yes | fallback, free |
| Cloudflare Workers AI | custom provider | 10k neurons/day free | model-dependent | model-dependent | experiment |
| OpenRouter free | `<model>:free` | $0, 50 req/day | model-dependent | model-dependent | smoke tests only |
| **DeepSeek** | **`deepseek/deepseek-flash`** | **paid: $0.15/$0.60 per 1M in/out off-peak** | **1,000,000** | **yes** | **ready option, needs a key** |
| DeepSeek | `deepseek/deepseek-v4-pro` | paid, higher | 1,000,000 | yes | ready option |

## 2. DeepSeek V4.1 Flash — the ready-to-enable paid option

### 2.1 Facts (all from official sources, 2026-12-11)

| Field | Value | Source |
|---|---|---|
| Provider id in OpenClaw | `deepseek` | https://docs.openclaw.ai/providers/deepseek |
| Auth env var | `DEEPSEEK_API_KEY` | same |
| API | OpenAI-compatible | same |
| Base URL | `https://api.deepseek.com` | same |
| Model ref | **`deepseek/deepseek-flash`** (name: "DeepSeek V4.1 Flash") | same, "Built-in catalog" table |
| Inputs | text, image | same |
| Context | **1,000,000 tokens** | same table |
| Max output | 384,000 tokens | same |
| Tool calls | supported (native, plus DSML recovery) | same, "Thinking and tools" |
| Plugin | `openclaw plugins install @openclaw/deepseek-provider` (official plugin) | same |
| Model id at the provider | `deepseek-flash` (the legacy `deepseek-v4-flash` is an alias routed to the same model) | https://api-docs.deepseek.com/quick_start/pricing |

**A correction on the context number.** You said 1,048,576. Neither official source states that figure: DeepSeek's pricing page says "CONTEXT LENGTH 1M", and OpenClaw's catalog says **1,000,000**. 1,048,576 is 2^20 and is a plausible engineering value, but it is not what the docs publish, so this repo uses **1,000,000**. If the live API reports a different ceiling, the catalog value is what OpenClaw will enforce.

**A correction on the price.** $0.15 input / $0.60 output per 1M tokens is the **off-peak** rate. OpenClaw's catalog lists the **peak** rates ($0.30 / $1.20) because its cost estimates default to peak, and states "Published off-peak rates are half those amounts". DeepSeek's page: "Off-peak rates are half of the peak rates. Peak hours are 01:00–04:00 and 06:00–10:00 UTC, Monday through Friday, excluding Chinese public holidays. All other hours are off-peak, including weekends and Chinese public holidays in full." So: **weekends are entirely off-peak**, and so are Cairo evenings (EET is UTC+2: peak 03:00–06:00 and 08:00–12:00 Cairo time, weekdays only).

### 2.2 It is paid, and that is the blocker

There is no free tier. DeepSeek deducts usage from a topped-up or granted balance ("the corresponding fees will be directly deducted from your topped-up balance or granted balance", https://api-docs.deepseek.com/quick_start/pricing). Creating the key needs a card at platform.deepseek.com.

So this is a **ready option that turns on with a key**, not a zero-budget option. Until the owner sets a ceiling, the default stays on the free Gemini model.

### 2.3 The config block

```json5
{
  env: { vars: { DEEPSEEK_API_KEY: "${DEEPSEEK_API_KEY}" } },   // value comes from the environment, never a literal
  agents: {
    defaults: {
      model: { primary: "deepseek/deepseek-flash" },
    },
  },
}
```

In this repo the key never appears in a file: it is a Codespaces secret named `DEEPSEEK_API_KEY` (see `docs/CODESPACES_SETUP.md` §5). OpenClaw reads it from the environment; for a daemon it also reads `~/.openclaw/.env`, which is inside the Codespace.

### 2.4 How to switch (and switch back)

```bash
# one-time: the official plugin
openclaw plugins install @openclaw/deepseek-provider

# key from platform.deepseek.com, stored as a Codespaces secret
openclaw models status                       # confirm the credential is visible

# official command from the provider page
openclaw models set deepseek/deepseek-flash

# equivalent, if you prefer writing the config path directly
openclaw config set agents.defaults.model.primary deepseek/deepseek-flash

# check it
openclaw models list --provider deepseek
```

Back to the free default:

```bash
openclaw models set google/gemini-4-hydrogen
```

Note from the provider page: fresh onboarding selects `deepseek/deepseek-v4-pro`, so if onboarding ran, the primary may be V4 Pro until you set Flash explicitly. Also, DeepSeek retired `deepseek-chat` and `deepseek-reasoner` on 2026-07-24 — those ids no longer work.

### 2.5 What it costs in practice

At $0.15 per 1M input and $0.60 per 1M output (off-peak), a heavy agent turn — say 30k input, 3k output — costs about **$0.006**. A hundred such turns cost about **$0.60**. That is cheap, but it is not zero, and every tool round trip is another call. The budget guard belongs in the runtime, not in good intentions: set a provider ceiling before the first run.

## 3. Free options (summary)

Full detail, including what is *not* free and why, is in `docs/FREE_PROVIDER_OPTIONS.md`. Short version: Gemini free tier is the default (no card, 1M context, tool calling, but free-tier traffic is "used to improve our products"); Groq is the fallback with small limits; OpenRouter free is 50 requests/day; Mistral, Cerebras, Hugging Face and GitHub Models are out (no free API, card required, or retired).

## 4. Rules that apply to every provider

- The key is an environment variable or a secret store entry. Never a literal in config, code, memory, a skill or a commit.
- `openclaw models status` verifies the credential without printing it.
- Switching provider or model is a configuration change, not a code change — but it changes where project data goes, so it is disclosed before the first use (`docs/SECURITY_AND_APPROVALS.md` §6).
- No silent fallback to another provider: a failure pauses the run.

## 5. Sources (accessed 2026-12-11)

- OpenClaw DeepSeek provider (provider id, auth, base URL, catalog, prices, `models set`): https://docs.openclaw.ai/providers/deepseek
- DeepSeek pricing (model ids, 1M context, per-token prices, peak/off-peak windows, billing from balance): https://api-docs.deepseek.com/quick_start/pricing
- OpenClaw provider directory: https://docs.openclaw.ai/providers
- OpenClaw custom providers (`models.providers`): https://docs.openclaw.ai/concepts/model-providers/custom-providers
