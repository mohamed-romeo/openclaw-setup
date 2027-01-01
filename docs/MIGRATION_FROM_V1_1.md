# Migration note: v1.1 design → v1.2 design


| v1.1 item | v1.2 status |
|---|---|
| `ADR/0001-runtime-choice.md` — build a minimal custom harness | **Superseded** by `docs/DECISION_RUNTIME.md` (adopt OpenClaw). Reversal justified with new evidence, not preference. |
| Environment audit and bwrap isolation probe | **Still valid** as environment evidence; re-verified today in `reports/BUILDER_CAPABILITY_AUDIT.md`. bwrap remains the fallback boundary if a local worker is ever needed. |
| Risk classes GREEN/YELLOW/RED, digest-bound approvals, workspace confinement | **Carried over** into `docs/SECURITY_AND_APPROVALS.md`. |
| Threat model | Carried over and rewritten for the Gateway + sandbox architecture (`docs/THREAT_MODEL.md`). |
| Tool contracts, data/privacy, roadmap | Carried over in substance; the runtime now owns most of the implementation, so they become configuration and acceptance criteria rather than build specs. |
| "Two-process split: credentialed core, credential-free worker" | **Kept as a principle**, now realised by OpenClaw's Gateway + sandbox worker instead of custom code. |
| Product identity | Changed: the product is `personal-agent`; INSTINCT is the builder. |

Nothing in v1.1 should be read as current guidance except the environment evidence and the isolation probe output.
