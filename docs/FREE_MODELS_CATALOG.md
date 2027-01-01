# Free Models Catalog — every free option OpenClaw can actually use

- Document ID: FREE-MODELS-1.0
- Written: 2026-12-11. Every model id, context size, limit and price below was read from an official page or a live API on that date. Free tiers change without notice — re-check before depending on one.
- Companion: `docs/MODEL_OPTIONS.md` (paid options, incl. DeepSeek V4.1 Flash) and `docs/FREE_PROVIDER_OPTIONS.md` (the zero-budget analysis).
- Hard filter used here: **tool calling is mandatory**. A model that cannot call tools cannot drive this agent.

## 0. Ranking (best for daily use first)

Ranked by what is documented, not by vibes: capability signals that are published, context, tool support, whether the free access is a standing tier or a trial, and how much the limits are actually knowable.

| # | Provider | Best free model | Context | Tools | Free access | Role |
|---|---|---|---|---|---|---|
| 1 | **NVIDIA** | `nvidia/nvidia/nemotron-3-ultra-550b-a55b` | 1,048,576 | yes | "free trial tier, no credit card" — free endpoint available | **primary for capability** |
| 2 | **Google Gemini** | `google/gemini-4-hydrogen` | 1,000,000 | yes | standing free tier, no billing account | **primary for reliability / fallback** |
| 3 | **Groq** | `groq/openai/gpt-oss-120b` | 131,072 | yes | free tier with small published limits | speed fallback |
| 4 | **OpenRouter** | `openrouter/meta/muse-ember-1.1:free` | 1,048,576 | yes | 50 requests/day | single-task fallback |
| 5 | **Cloudflare Workers AI** | `@cf/meta/llama-3.1-8b-instruct-fp8-fast` | model-dependent | per model | 10,000 neurons/day | experiment |
| — | Nous Portal | free models listed in its catalog | — | — | — | **community plugin, not official** |

Two honest notes about that ordering:

1. **"Power" is not something I can rank from documents.** NVIDIA publishes 561B total / 55B active for Ultra; Groq's model is a 120B open-weight model; Google publishes no size for Gemini 4 Hydrogen. Nobody publishes a head-to-head on *this* agent's tasks. If a real ranking matters, run a three-task bake-off (§10) and rank on results, not on parameter counts.
2. **NVIDIA is first on capability and second on certainty.** Its free access is described as a *trial* tier with **no published rate limits**, while Gemini's free tier is a standing tier with a documented pricing page. That is why both are listed as primary-ish: NVIDIA for the strongest free model, Gemini as the one to fall back to when NVIDIA throttles.

## 0.5 Head-to-head: Nemotron 3 Ultra vs Gemini 4 Hydrogen vs Groq gpt-oss-120b

| | **NVIDIA Nemotron 3 Ultra** | **Google Gemini 4 Hydrogen** | **Groq gpt-oss-120b** |
|---|---|---|---|
| Model ref | `nvidia/nvidia/nemotron-3-ultra-550b-a55b` | `google/gemini-4-hydrogen` | `groq/openai/gpt-oss-120b` |
| Size (published) | 561B total / 55B active (OpenClaw says 550B/55B — see the conflict note) | not published | 120B open-weight |
| Context | 1,048,576 | 1,000,000 | 131,072 |
| Max output | 8,192 (bundled row) | not stated in the sources read | 65,536 |
| Tool calling | **Supported** (build.nvidia.com capability table) | yes (function calling is an API feature) | yes (tool use documented) |
| Structured output | **Not supported** (per NVIDIA's own table) | yes (JSON mode is a documented Gemini feature) | not stated |
| Free access | "free trial tier with no credit card required"; free endpoint available | standing free tier, no billing account | free tier, small published limits |
| Rate limits | **not published** (community reports ~40 RPM — unverified) | not published; shown per project in AI Studio | published but the two pages disagree (30 RPM/8K TPM vs 250K TPM) |
| Privacy on free tier | not stated in the pages read | **"Used to improve our products: Yes"** | not stated |
| Speed | not published | not published | very fast (LPU), ~500–1000 tok/s claimed |
| Failure mode for an agent | unknown throttling; no structured output | silent billing if you drift to a paid model id | 429s once 8K TPM is exhausted |
| Best for | strongest free model, long context | daily driving with the least surprise | fast turns, small contexts |

**Conflict recorded, not resolved:** OpenClaw's page says Ultra is "550B total / 55B active"; build.nvidia.com's model page says "Parameters: 561B". Both are official. The model id is the same; the size differs by source. I have not chosen one — the id is what matters for configuration.

## 1. NVIDIA — Nemotron 3 Ultra (rank 1 on capability)

| Field | Value |
|---|---|
| Provider id | `nvidia` (bundled; auto-enables when `NVIDIA_API_KEY` is set) |
| Plugin | none documented — OpenClaw ships the provider and defaults it to Nemotron 3 Ultra |
| Auth env | `NVIDIA_API_KEY` |
| Secret name in Codespaces | `NVIDIA_API_KEY` |
| Base URL | `https://integrate.api.nvidia.com/v1` (OpenAI-compatible, `openai-completions` adapter) |
| Card required | **No** — "All models offer a free trial tier with no credit card required. Sign in to generate an API key." (build.nvidia.com/llms.txt) |
| Free limits | **Not published.** NVIDIA's own material does not state RPM/TPM. Community reports ~40 RPM, which I could not confirm on an official page. |
| Tool calling | **Supported** — build.nvidia.com's capability table for `nemotron-3-ultra-550b-a55b` |
| Structured output | **Not supported** (same table) |
| Context / output | 1,048,576 / 8,192 (OpenClaw's bundled row) |

**The model ref has the provider name twice** — `nvidia/nvidia/nemotron-3-ultra-550b-a55b` — because the provider id is `nvidia` and the vendor inside the catalog is also `nvidia`. Typing it once will not resolve.

Other NVIDIA-hosted models in OpenClaw's bundled catalog:

| Model ref | Name | Context | Max output |
|---|---|---|---|
| `nvidia/nvidia/nemotron-3.5-lightning-30b-a3b` | Nemotron 3.5 Lightning 30B | 1,048,576 | 16,384 |
| `nvidia/nvidia/nemotron-3.5-super-vl-120b-a12b` | Nemotron 3.5 Super VL (text/image/video) | 1,048,576 | 8,192 |
| `nvidia/moonshotai/kimi-k2.6` | Kimi K2.6 | 262,144 | 65,536 |

```bash
# key from https://build.nvidia.com/settings
export NVIDIA_API_KEY="nvapi-..."        # or the Codespaces secret with this exact name
openclaw onboard --auth-choice nvidia-api-key   # optional: stores it for a daemon
openclaw models set nvidia/nvidia/nemotron-3-ultra-550b-a55b
openclaw models list --provider nvidia
```

```json5
{
  env: { vars: { NVIDIA_API_KEY: "${NVIDIA_API_KEY}" } },
  models: {
    providers: {
      nvidia: { baseUrl: "https://integrate.api.nvidia.com/v1", api: "openai-completions" },
    },
  },
  agents: {
    defaults: {
      model: { primary: "nvidia/nvidia/nemotron-3-ultra-550b-a55b" },
    },
  },
}
```

Notes from OpenClaw's provider page that change behaviour:

- OpenClaw's bundled Ultra row disables template thinking by default (`chat_template_kwargs.enable_thinking: false`) so the visible answer is the answer. Opt in per-model if you want reasoning traces.
- Some NVIDIA-hosted models take longer than the ~120 s idle watchdog before the first chunk; raise the **provider** timeout (`timeoutSeconds`), not the whole runtime.
- Cost fields default to `0` in OpenClaw because NVIDIA currently offers free API access; "Check build.nvidia.com for the latest availability and rate-limit details."

## 2. Google Gemini — reliable primary / fallback

| Field | Value |
|---|---|
| Provider id | `google` |
| Plugin | none — bundled provider; onboarding: `openclaw onboard --auth-choice gemini-api-key` |
| Auth env | `GEMINI_API_KEY` or `GOOGLE_API_KEY` |
| Secret name in Codespaces | `GEMINI_API_KEY` |
| Card required | **No** — the free tier needs no billing account ("Free tier: active project or free trial; some projects need verification") |
| Free limits | Not published as fixed numbers. Google: limits "depend on a variety of factors (such as your usage tier) and can be viewed in Google AI Studio ... Specified rate limits are not guaranteed." |
| Tool calling | Yes — function calling is a documented API feature |

**Free-tier models today** (free tier column on the pricing page, 2026-12-11):

| Model ref for OpenClaw | Gemini id | Context | Notes |
|---|---|---|---|
| `google/gemini-4-hydrogen` | `gemini-4-hydrogen` | **1,000,000** (documented) | best free daily driver |
| `google/gemini-3.8-flash` | `gemini-3.8-flash` | not stated in the source read | strong general model |
| `google/gemini-3.6-flash` | `gemini-3.6-flash` | not stated | |
| `google/gemini-3.5-flash-lite` | `gemini-3.5-flash-lite` | not stated | replacement for `gemini-2.5-flash` |
| `google/gemini-3.1-flash-lite` | `gemini-3.1-flash-lite` | not stated | |
| `google/gemini-3-flash-preview` | `gemini-3-flash-preview` | not stated | preview, limits more restricted |
| `google/gemini-2.5-flash-lite` | `gemini-2.5-flash-lite` | not stated | legacy, still served |

**Not free on Gemini:** `gemini-4-carbon`, `gemini-4-neon`, `gemini-3.1-pro-preview`, and all image/TTS models marked "Not available".

**A trap worth knowing:** OpenClaw's default model is `google/gemini-4-argon`, and Google's models page says: "`gemini-4-argon` is deprecated. Effective December 15, 2026, it will no longer be available to select in Google AI Studio. API requests to `gemini-4-argon` will automatically route to `gemini-4-carbon` **at Gemini 4 Carbon rates**" — and Carbon is not on the free tier. So after 2026-12-15, anyone still on the default silently starts paying. Set the primary explicitly.

**Privacy:** free-tier rows on the pricing page say "Used to improve our products: **Yes**". Do not put confidential data through the free tier.

```json5
{
  env: { vars: { GEMINI_API_KEY: "${GEMINI_API_KEY}" } },
  agents: { defaults: { model: { primary: "google/gemini-4-hydrogen" } } },
}
```

```bash
openclaw models list --provider google      # confirms which ids your key can use
```

## 3. Groq — speed fallback

| Field | Value |
|---|---|
| Provider id | `groq` |
| Plugin | **official external plugin**: `openclaw plugins install @openclaw/groq-provider` |
| Auth env | `GROQ_API_KEY` |
| Secret name in Codespaces | `GROQ_API_KEY` |
| Base URL | `https://api.groq.com/openai/v1` (OpenAI-compatible) |
| Card required | **not stated in the pages read → UNVERIFIED** |
| Tool calling | Yes — documented tool-use API |

Free-tier chat models (from the rate-limits page, 2026-12-11):

| Model ref for OpenClaw | Context | Free-tier limits as published |
|---|---|---|
| `groq/openai/gpt-oss-120b` | 131,072 | 30 RPM · 1K RPD · 8K TPM · 200K TPD |
| `groq/openai/gpt-oss-20b` | 131,072 | 30 RPM · 1K RPD · 8K TPM · 200K TPD |
| `groq/qwen/qwen3.8-27b` | not stated | 30 RPM · 1K RPD · 8K TPM · 200K TPD |

**Conflict, stated plainly:** the rate-limits page publishes those numbers and calls them "the base limits for the Developer plan", while the models page lists the same model as "250K TPM 1K RPM (DEVELOPER PLAN)". Groq's own instruction is to read your organization's limits page in the console. Treat the table as an upper bound on what the free tier might allow, not a promise.

The 8K TPM ceiling is the real constraint: one large tool result can exhaust a minute's budget, so expect 429s on long tasks. That is why Groq is a fallback, not the primary.

```json5
{
  env: { vars: { GROQ_API_KEY: "${GROQ_API_KEY}" } },
  agents: { defaults: { model: { primary: "groq/openai/gpt-oss-120b" } } },
}
```

## 4. OpenRouter — free models (single-task fallback)

| Field | Value |
|---|---|
| Provider id | `openrouter` |
| Plugin | provider is documented on OpenClaw's provider page (OAuth and API-key onboarding); no separate plugin install is documented |
| Auth env | `OPENROUTER_API_KEY` |
| Secret name in Codespaces | `OPENROUTER_API_KEY` |
| Card required | not stated → UNVERIFIED (free models work without credits) |
| Free limits | **20 requests/minute and 50 requests/day** while lifetime credits purchased are below 10; 1,000/day once you have bought ≥10 credits |
| Tool calling | per model — the list below is filtered to models that advertise `tools` |

Free models available on 2026-12-11 (live `https://openrouter.ai/api/v1/models`, filtered to zero prompt *and* zero completion price):

| Model ref for OpenClaw | Context | Tools |
|---|---|---|
| `openrouter/meta/muse-ember-1.1:free` | 1,048,576 | yes |
| `openrouter/nvidia/nemotron-3-ultra-550b-a55b:free` | 1,000,000 | yes |
| `openrouter/nvidia/nemotron-3.5-lightning:free` | 1,000,000 | yes |
| `openrouter/nvidia/nemotron-3.5-super-vl:free` | 1,000,000 | yes |
| `openrouter/scaledown/toolcall:free` | 1,000,000 | yes |
| `openrouter/nvidia/nemotron-3-nano-omni-30b-a3b-reasoning:free` | 256,000 | yes |
| `openrouter/recursive/flint-v1.1:free` | 262,144 | yes |
| `openrouter/~recursive/flint-latest:free` | 262,144 | yes |
| `openrouter/google/gemma-4-31b-it:free` | 262,144 | yes |
| `openrouter/google/gemma-4-26b-a4b-it:free` | 262,144 | yes |
| `openrouter/liquid/lfm-3-1.7b:free` | 262,144 | yes |
| `openrouter/openrouter/free` | 200,000 | yes (router) |

Fifty requests a day is roughly **two or three real agent tasks**. Use it for a single run when the primary is rate-limited, not as a daily driver. OpenClaw's own page warns: "OpenClaw does not assume a permanent free tier."

```json5
{
  env: { vars: { OPENROUTER_API_KEY: "${OPENROUTER_API_KEY}" } },
  agents: { defaults: { model: { primary: "openrouter/meta/muse-ember-1.1:free" } } },
}
```

## 5. Cloudflare Workers AI — experiment

| Field | Value |
|---|---|
| Provider id | not a listed provider → custom provider via `models.providers` |
| Auth env | `CLOUDFLARE_API_TOKEN` (plus your account id in the URL) |
| Secret names in Codespaces | `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID` |
| Card required | **No** — Workers Free plan |
| Free limits | "10,000 Neurons per day at no charge" on the Workers Free plan |
| Tool calling | Documented ("Traditional Function Calling"), **per model** — verify before use |
| Base URL | `https://api.cloudflare.com/client/v4/accounts/<ACCOUNT_ID>/ai/v1` |

Example models from Cloudflare's price table (small models; 10k neurons/day buys roughly a couple of million input tokens on the 8B):

```json5
{
  agents: { defaults: { model: { primary: "cfworkers/@cf/meta/llama-3.1-8b-instruct-fp8-fast" } } },
  models: {
    mode: "merge",
    providers: {
      cfworkers: {
        baseUrl: "https://api.cloudflare.com/client/v4/accounts/${CLOUDFLARE_ACCOUNT_ID}/ai/v1",
        api: "openai-completions",
        apiKey: "${CLOUDFLARE_API_TOKEN}",
        models: [{ id: "@cf/meta/llama-3.1-8b-instruct-fp8-fast", name: "Llama 3.1 8B (Workers AI)" }],
      },
    },
  },
}
```

## 6. Local models (free, but not free here)

OpenClaw supports Ollama, LM Studio, vLLM, SGLang and llama.cpp as local runtimes — genuinely free of API cost. They are listed for completeness and **not recommended for this deployment**: a Codespaces machine has 8 GB RAM and no GPU, so only tiny models would run, and the install is a YELLOW action of several GB. `docs/MODEL_OPTIONS.md` §4 keeps them out of the MVP.

## 7. Providers that look free but are not (checked, 2026-12-11)

| Provider | Reality |
|---|---|
| Mistral | "Free mode includes a monthly allowance ... but no API usage ... fail with HTTP status 402" |
| Cerebras | $5 trial requires a verified payment method; "No ... permanently free tier" |
| Hugging Face Inference | Free accounts: "Monthly Credits: None" |
| Z.AI (GLM) | every model is paid; the "Limited-time Free" column is **cached input storage**, not the model |
| GitHub Models | retired 2026-07-30 |
| Nous Portal | free models exist, but OpenClaw support is a **community ClawHub plugin**, not official |

## 8. Declared fallback chain (optional, and not silent)

OpenClaw supports an explicit fallback list. A *declared* chain is not a silent switch — but each provider in the chain sees your data, so adding one is a disclosure, not a convenience:

```json5
{
  agents: {
    defaults: {
      model: {
        primary: "nvidia/nvidia/nemotron-3-ultra-550b-a55b",
        fallbacks: ["google/gemini-4-hydrogen", "groq/openai/gpt-oss-120b"],
      },
    },
  },
}
```

Only enable it after deciding you are comfortable with all three providers seeing project content — NVIDIA, Google and Groq each receive the prompts and tool results. If not, leave `fallbacks` out and switch manually — the run pauses instead of silently changing where data goes.

## 9. Secrets, once

| Provider | Codespaces secret name | Notes |
|---|---|---|
| NVIDIA | `NVIDIA_API_KEY` | key from https://build.nvidia.com/settings; provider auto-enables when it is set |
| Google | `GEMINI_API_KEY` | `GOOGLE_API_KEY` also accepted |
| Groq | `GROQ_API_KEY` | after installing `@openclaw/groq-provider` |
| OpenRouter | `OPENROUTER_API_KEY` | |
| Cloudflare | `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID` | account id is not a secret, but keeping it together is simpler |

Add them at **GitHub → Settings → Codespaces → Secrets**, select the repo, then **stop and restart the codespace** — secrets are injected at start. Never paste a key into chat or a file.

## 10. Bake-off: how to actually rank them (one hour, free)

No document can tell you which of these three is better *for this agent*. Run the same three tasks on each and keep the transcript:

1. **Tool call sanity** — "list the files in the workspace and read the README". Pass = it emits a real tool call, not prose that describes one.
2. **Multi-step** — "find the test that covers X, run it, and report the exit code". Pass = it calls the tool twice and reports the real output.
3. **Long context** — paste a 200 KB log and ask for the one line that shows the failure. Pass = it finds it without truncation errors.

For each model record: did it finish, how many tool round trips, wall time, any 429, and the exact model ref used. That table is the only honest ranking, and it takes about an hour on free tiers.

## 11. What is not verified here

- Groq: whether signup needs a card; which of the two published rate-limit tables applies to a new free account.
- OpenRouter: whether signup needs a card.
- Gemini: the actual RPM/TPM/RPD for `gemini-4-hydrogen` on a new Egyptian account (Google publishes no fixed number; it is per project and shown in AI Studio).
- Context windows for the Gemini 3.x models (not stated on the pages read — the 1,000,000 figure is documented only for Gemini 4 Hydrogen).
- Cloudflare: which Workers AI models support traditional function calling today.
- NVIDIA: the actual rate limits (NVIDIA publishes none; the ~40 RPM figure is community-sourced), and whether the "free trial tier" is time-bounded for a new account.
- Whether NVIDIA's free tier stays free: its own docs call it a trial tier.
- Every free tier can change without notice. Re-check the linked page before relying on it.

## 12. Sources (all accessed 2026-12-11)

- Gemini pricing (free tier per model, "used to improve our products"): https://ai.google.dev/gemini-api/docs/pricing
- Gemini models (ids, deprecations, argon → carbon routing): https://ai.google.dev/gemini-api/docs/models
- Gemini rate limits: https://ai.google.dev/gemini-api/docs/rate-limits
- Gemini function calling: https://ai.google.dev/gemini-api/docs/function-calling
- OpenClaw Google provider: https://docs.openclaw.ai/providers/google
- OpenClaw Groq provider (plugin, base URL, model): https://docs.openclaw.ai/providers/groq
- Groq rate limits: https://console.groq.com/docs/rate-limits
- Groq models (context, limits): https://console.groq.com/docs/models
- Groq tool use: https://console.groq.com/docs/tool-use
- OpenClaw OpenRouter provider: https://docs.openclaw.ai/providers/openrouter
- OpenRouter limits (free-model caps): https://openrouter.ai/docs/api-reference/limits
- OpenRouter free model list (live): https://openrouter.ai/api/v1/models
- Cloudflare Workers AI pricing (10k neurons/day): https://developers.cloudflare.com/workers-ai/platform/pricing/
- Cloudflare OpenAI-compatible endpoints: https://developers.cloudflare.com/workers-ai/configuration/open-ai-compatibility/
- Cloudflare function calling: https://developers.cloudflare.com/workers-ai/features/function-calling/
- OpenClaw custom providers: https://docs.openclaw.ai/concepts/model-providers/custom-providers
- Mistral limits (no free API): https://docs.mistral.ai/deployment/laplateforme/tier/
- Cerebras limits (card required): https://inference-docs.cerebras.ai/support/rate-limits
- Hugging Face pricing (no free credits): https://huggingface.co/docs/inference-providers/pricing
- Z.AI pricing: https://docs.z.ai/guides/overview/pricing
- GitHub Models retirement: https://docs.github.com/en/github-models/use-github-models/prototyping-with-ai-models
- OpenClaw NVIDIA provider (bundled provider, default Ultra, model refs, timeouts): https://docs.openclaw.ai/providers/nvidia
- NVIDIA build catalog landing page ("Free inference with leading models"): https://build.nvidia.com/
- NVIDIA API key / base URL / "free trial tier with no credit card required": https://build.nvidia.com/llms.txt
- Nemotron 3 Ultra model page (capabilities: function calling supported, structured output not supported; "Free Endpoint: Available"; 1M context): https://build.nvidia.com/nvidia/nemotron-3-ultra-550b-a55b
