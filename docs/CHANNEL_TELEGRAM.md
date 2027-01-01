# Telegram Channel — onboarding plan (not started)

- Requirement IDs: CHN-01, CHN-02, CHN-03 · Tests: AT-08, AT-21, AT-22, AT-26
- Rule: the phone is a **control channel**. It never hosts the Gateway.

## Steps (each gated)

1. Owner creates the bot in Telegram and stores the token in the runtime's secret store — never in chat, never in a file in the repo.
2. Enable the Telegram adapter with the token **reference**.
3. Verify the Gateway is still loopback-only (no public bind was introduced by enabling the channel).
4. Owner sends a first DM; the runtime must answer with a pairing challenge, not with tool execution.
5. Owner approves the pairing; the sender identity is recorded.
6. Prove: an unpaired account cannot invoke any tool (AT-08); sessions for two senders are isolated (AT-22); an outbound message requires a preview and an exact approval the first time (AT-26).
7. Groups stay disabled. Enabling a group later requires an allowlist and a mention gate, and its own approval.

## What not to do

- Do not paste the bot token into the conversation with the agent.
- Do not enable the channel "to test it" before pairing works.
- Do not forward unknown senders' messages into a session with tools.
