# Free Provider Options for OpenClaw (zero budget)

- Document ID: PROVIDERS-FREE-1.0
- Written: 2026-12-11. Every number below was read from an official page on that date; prices and limits change, so re-check before relying on them.
- Constraint from the owner: **no spending at all** — so a "free tier" here means usable without adding a payment method.
- Hard requirement: the provider must support **tool calling**, because the agent runs tools.
- Requirement IDs: PR-02, SEC-04 · Tests: AT-02, AT-05

## 0. The one correction to the brief

**GitHub Models no longer exists.** GitHub's own docs say: "As of July 30, 2026, GitHub Models has been fully retired. The playground, model catalog, inference API, and bring your own key (BYOK) are no longer available to any customer." (https://docs.github.com/en/github-models/use-github-models/prototyping-with-ai-models, accessed 2026-12-11). GitHub Copilot is a different product and is not a free model API. So GitHub Models is off the table — not because of limits, because of retirement.

## 1. Summary

| Provider | OpenClaw support | Card needed? | Free allowance (as documented) | Context | Tool calling | Verdict |
|---|---|---|---|---|---|---|
| **Google Gemini API (AI Studio)** | Official, bundled provider `google` | **No** (free tier needs no billing account) | Free of charge per token on free-tier models; exact RPM/TPM/RPD are shown per project in AI Studio, not published as fixed numbers | 1M on Gemini 4 Hydrogen | Yes (function calling is a documented API feature) | **PRIMARY** |
| **Groq** | Official plugin `@openclaw/groq-provider` | Not stated in the docs read | Rate-limit table published, but two official pages label it differently (see §3) | 131,072 on gpt-oss-120b | Yes (tool use documented) | **FALLBACK** |
| **Cloudflare Workers AI** | Not a listed provider; reachable as a custom OpenAI-compatible provider | No (Workers Free plan) | 10,000 Neurons/day | Model-dependent | Model-dependent | Viable third option |
| **OpenRouter (free models)** | Official provider | No | Free `:free` models: **20 req/min, 50 req/day** while lifetime credits < 10 | Model-dependent | Model-dependent | Too tight for an agent |
| **Mistral** | Official provider | n/a | **No free API at all** — "Free mode includes a monthly allowance ... but no API usage ... fail with HTTP status 402" | — | — | **Ruled out** |
| **Cerebras** | Official provider | **Yes** (verified payment method required for the $5 trial) | $5 credits, expire after 30 days; "No ... permanently free tier" | — | — | **Ruled out** (needs a card) |
| **Hugging Face Inference** | Official provider | Yes (credits purchase) | Free accounts: **no monthly credits** | — | — | **Ruled out** |
| **Nous Portal** | **Community plugin on ClawHub**, not official | Not verified | Catalog lists free models (e.g. "Upstage: Solar Mini 4.5 (free) FREE") | Model-dependent | Not verified | Optional, unofficial |
| **GitHub Models** | — | — | **Retired 2026-07-30** | — | — | **Gone** |

## 2. Google Gemini API — the primary recommendation

**Why it fits:** no card, 1M context, tool calling is a first-class API feature, and OpenClaw ships the provider.

Official facts:

- Free tier exists and is free of charge per token: pricing page rows show "Input price: Free of charge / Output price: Free of charge" for free-tier models (https://ai.google.dev/gemini-api/docs/pricing, accessed 2026-12-11).
- **Not every model is free.** The same page states "Gemini 4 Carbon is not available on the Free tier" and "Gemini 4 Neon is not available on the Free tier". `Gemini 4 Hydrogen` is available on the free tier.
- Context: Gemini 4 Hydrogen is described as having a "unified 1M-token context window" (same page).
- Rate limits: Google publishes per-model tables for some specialized models, but for the main chat models the page says limits "depend on a variety of factors (such as your usage tier) and can be viewed in Google AI Studio ... Specified rate limits are not guaranteed and actual capacity may vary." (https://ai.google.dev/gemini-api/docs/rate-limits). **So I will not quote an RPM/RPD number for Gemini 4 Hydrogen — Google does not publish one as a fixed figure.** Anyone who gives you "15 requests per minute" for it is quoting an older or different table.
- Tool calling: documented feature with its own guide (https://ai.google.dev/gemini-api/docs/function-calling).
- OpenClaw: provider id `google`, auth via `GEMINI_API_KEY` or `GOOGLE_API_KEY`, default model `google/gemini-4-argon`, onboarding with `openclaw onboard --auth-choice gemini-api-key` (https://docs.openclaw.ai/providers/google).

**Privacy caveat you must know before using it:** the pricing page's free-tier rows say "Used to improve our products: **Yes**" (paid rows say No). Free Gemini traffic may be used to improve Google's products. That conflicts with the project's local-first privacy posture, so: do not send confidential project data through the free tier, and tell the owner this in plain words rather than hiding it in a doc.

**Setup:**

```bash
# key from https://aistudio.google.com/apikey  (no billing account required for the free tier)
export GEMINI_API_KEY="..."            # or a Codespaces secret with this exact name
openclaw models status                 # confirms the credential is visible
openclaw config set agents.defaults.model.primary google/gemini-4-hydrogen
openclaw models list --provider google # confirms the model id exists on your key
```

If `google/gemini-4-hydrogen` is not listed for your key, run `openclaw models list --provider google` and pick a free-tier model from that list — the catalog is refreshed live from Gemini's `models.list` API, per the OpenClaw provider page.

## 3. Groq — the fallback

- OpenClaw: provider id `groq`, **official external plugin** (`openclaw plugins install @openclaw/groq-provider`), auth `GROQ_API_KEY`, OpenAI-compatible, base URL `https://api.groq.com/openai/v1`, suggested chat default `groq/openai/gpt-oss-120b` (https://docs.openclaw.ai/providers/groq).
- Context: 131,072 tokens for `openai/gpt-oss-120b` and `openai/gpt-oss-20b` (https://console.groq.com/docs/models).
- Tool calling: documented (https://console.groq.com/docs/tool-use).
- **Rate limits are the problem, and the docs disagree with themselves:**
  - The rate-limits page publishes a table (e.g. `openai/gpt-oss-120b`: 30 RPM, 1K RPD, 8K TPM, 200K TPD) and describes those rows as "the base limits for the Developer plan" (https://console.groq.com/docs/rate-limits).
  - The models page lists the same model with "RATE LIMITS (DEVELOPER PLAN) 250K TPM 1K RPM" (https://console.groq.com/docs/models).
  - Groq's own instruction: "You can view the current, exact rate limits for your organization on the limits page in your account settings."
  - **Conclusion: read your own console limits page after signup; do not trust either published table as your limit.** What is safe to say: the free allowance is small (single-digit thousands of tokens per minute in the lower tier), so long agent runs will hit 429s.
- Whether Groq requires a card at signup is **not stated** in the pages read → `NOT VERIFIED`.

```bash
openclaw plugins install @openclaw/groq-provider
export GROQ_API_KEY="gsk_..."
openclaw models status
openclaw config set agents.defaults.model.primary groq/openai/gpt-oss-120b
```

## 4. OpenRouter — technically official, practically too small

- Free variants are model IDs ending in `:free`. With lifetime credits below 10: **20 requests/minute and 50 requests/day**; with 10+ credits purchased: 20/min and 1000/day (https://openrouter.ai/docs/api-reference/limits).
- A single agent task easily spends 10–30 model calls (each tool call is a round trip), so 50/day is roughly **two or three real tasks per day**.
- OpenClaw's own provider page warns: "Availability and trial pricing are controlled by OpenRouter; OpenClaw does not assume a permanent free tier." (https://docs.openclaw.ai/providers/openrouter)
- Verdict: usable for a smoke test (`openrouter/auto`), not as the daily driver.

## 5. Cloudflare Workers AI — the genuinely free third option

- Free allocation: "Our free allocation allows anyone to use a total of 10,000 Neurons per day at no charge" on the Workers Free plan (https://developers.cloudflare.com/workers-ai/platform/pricing/).
- OpenAI-compatible endpoint exists: base URL `https://api.cloudflare.com/client/v4/accounts/<ACCOUNT_ID>/ai/v1` with Chat Completions at `/v1/chat/completions` (https://developers.cloudflare.com/workers-ai/configuration/open-ai-compatibility/).
- Not in OpenClaw's official provider list, so it is wired through `models.providers` (see §6).
- Tool calling is **model-dependent** — verify per model before relying on it. 10k Neurons/day is roughly a couple of million input tokens on the small Llama models, so it is a real allowance but with small models.

## 6. Does OpenClaw accept a custom OpenAI-compatible provider? Yes.

From https://docs.openclaw.ai/concepts/model-providers/custom-providers (accessed 2026-12-11): "Use `models.providers` (or `models.json`) to add custom providers or OpenAI/Anthropic-compatible proxies." The documented shape:

```json5
{
  agents: { defaults: { model: { primary: "my-studio/qwen3.8" } } },
  models: {
    mode: "merge",
    providers: {
      "my-studio": {
        baseUrl: "https://studio.example.ts.net/v1",
        api: "openai-completions",
        apiKey: "${MY_STUDIO_API_KEY}",
        models: [{ id: "qwen3.8", name: "Qwen3.8" }],
      },
    },
  },
}
```

Notes that matter here, all from that page:

- `api: "openai-completions"` is the OpenAI-compatible adapter.
- `apiKey: "${ENV_VAR}"` reads the key from the environment — the key never lands in the config file.
- For a server that does not check auth, `auth: "none"` is supported (not our case).
- Custom models need an explicit `models[]` row with at least `id` and `name`; a model is not registered by the `primary` string alone.
- The page warns that a custom endpoint does not inherit the catalog's capabilities, so `compat` fields and `input: ["text","image"]` must be set deliberately if needed.

Cloudflare example (fill your own account id and a model id from Cloudflare's catalog):

```json5
{
  agents: { defaults: { model: { primary: "cfworkers/@cf/meta/llama-3.1-8b-instruct-fp8-fast" } } },
  models: {
    mode: "merge",
    providers: {
      cfworkers: {
        baseUrl: "https://api.cloudflare.com/client/v4/accounts/<ACCOUNT_ID>/ai/v1",
        api: "openai-completions",
        apiKey: "${CLOUDFLARE_API_TOKEN}",
        models: [{ id: "@cf/meta/llama-3.1-8b-instruct-fp8-fast", name: "Llama 3.1 8B (Workers AI)" }],
      },
    },
  },
}
```

## 7. Recommendation for this owner

**Primary: Google Gemini API free tier**, model `google/gemini-4-hydrogen`.
Reason: no card, 1M context, documented tool calling, official OpenClaw provider, and the best free model quality available without payment. The cost is the privacy trade-off (free tier data is used to improve Google's products) — acceptable for a personal agent working on its own project files, not for confidential third-party data.

**Fallback: Groq**, model `groq/openai/gpt-oss-120b`, once the plugin is installed.
Reason: no card as far as the docs show, 131k context, documented tool use, very fast. The risk is the small per-minute allowance and the fact that two official pages disagree about it.

**Not recommended as the daily driver:** OpenRouter free (50 req/day), Cloudflare Workers AI (small models; keep as an experiment), Nous Portal (unofficial ClawHub plugin), Mistral/Cerebras/Hugging Face (no usable free API), GitHub Models (retired).

## 8. What is not verified

- Whether Groq asks for a card at signup (not stated in the pages read).
- The exact free-tier RPM/TPM/RPD for Gemini 4 Hydrogen on a new Egyptian Google account (Google says check AI Studio; limits are per project and not guaranteed).
- Whether the specific Groq free tier is the 30 RPM table or the 250K TPM table — the two official pages disagree.
- Tool-calling support per Cloudflare Workers AI model.
- Whether Nous Portal requires payment before any free model is usable.
- All of it should be re-checked on the day the key is created, because provider terms change without notice.

## 9. Sources (all accessed 2026-12-11)

- OpenClaw provider directory: https://docs.openclaw.ai/providers
- OpenClaw Google provider: https://docs.openclaw.ai/providers/google
- OpenClaw Groq provider: https://docs.openclaw.ai/providers/groq
- OpenClaw OpenRouter provider: https://docs.openclaw.ai/providers/openrouter
- OpenClaw custom providers: https://docs.openclaw.ai/concepts/model-providers/custom-providers
- Gemini pricing: https://ai.google.dev/gemini-api/docs/pricing
- Gemini rate limits: https://ai.google.dev/gemini-api/docs/rate-limits
- Gemini function calling: https://ai.google.dev/gemini-api/docs/function-calling
- Groq rate limits: https://console.groq.com/docs/rate-limits
- Groq models: https://console.groq.com/docs/models
- Groq tool use: https://console.groq.com/docs/tool-use
- OpenRouter limits: https://openrouter.ai/docs/api-reference/limits
- Cloudflare Workers AI pricing: https://developers.cloudflare.com/workers-ai/platform/pricing/
- Cloudflare OpenAI compatibility: https://developers.cloudflare.com/workers-ai/configuration/open-ai-compatibility/
- Mistral usage/limits (no free API): https://docs.mistral.ai/deployment/laplateforme/tier/
- Cerebras rate limits (free trial requires payment method): https://inference-docs.cerebras.ai/support/rate-limits
- Hugging Face Inference pricing (free users: no credits): https://huggingface.co/docs/inference-providers/pricing
- Nous Portal: https://portal.nousresearch.com/ and the community plugin https://clawhub.ai/jason-allen-oneal/plugins/openclaw-nous-portal
- GitHub Models retirement: https://docs.github.com/en/github-models/use-github-models/prototyping-with-ai-models
