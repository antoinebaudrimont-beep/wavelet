# Pocket Dashboard - Agent Instructions

## 1. Authority and scope

- Antoine Baudrimont is the project owner. He approves scope, architecture, milestone transitions and publication.
- ChatGPT is used for planning and reviewing proposals. Codex CLI implements authorized tasks on the target Linux device.
- ROADMAP.md defines the product objectives and milestone acceptance criteria. README.md records the project status and operating instructions.
- If the instructions conflict, a decision is missing, or a proposed change exceeds the approved scope, stop and ask the owner. Never invent approval.

## 2. Working method

1. Read AGENTS.md, ROADMAP.md, README.md and the current Git status before starting a task.
2. Identify the active milestone and the exact deliverable. Present a short plan for non-trivial work.
3. Inspect only relevant files and verify assumptions before changing anything.
4. Implement the smallest robust solution. Run focused tests and validate on the target device where practical.
5. Report results, limitations, changed files, test evidence and the next proposed step. Update README.md when the project status changes.

Work only on the active milestone. Do not start the next milestone until the owner accepts the current one. Keep agent reports concise and shareable between Codex and ChatGPT.

## 3. Product constraints

- Portable across low-resource Linux touchscreen devices; the first target is the iPhone 7 (A1778, d101) running Omarchy A on Orchard Linux.
- Nord visual identity, touchscreen-first, with keyboard and mouse operation where available.
- Prefer lightweight, modular components and existing reliable tools. Do not commit to a language, framework, UI toolkit or playback engine before M0 approval.
- Keep dependencies minimal. Avoid unnecessary background work and heavyweight frameworks.
- A module must not depend on unrelated modules for normal operation. A failure in one module must not disable the entire application.
- Never assume functional speakers, Bluetooth audio, reliable suspend, or hardware acceleration without evidence from the target.
- Protect battery life and thermal stability. Do not change charging thresholds, system sleep policy, boot configuration, kernel, firmware, or Omarchy core components without owner approval.
- The application must never require root privileges during normal operation.

## 4. Security and device protection

- Treat the project directory as the normal write boundary. Ask before changing system configuration, installing packages, or touching unrelated files.
- Keep credentials, tokens, private keys, personal data and machine-specific sensitive configuration out of Git. Use local configuration and provide sanitized examples.
- Monitoring is read-only and uses explicitly authorized connections. Do not execute arbitrary commands supplied by the UI or external services.
- Do not expose a network listener beyond localhost without explicit approval. Do not open firewall ports, disable security controls or configure public access.
- Do not modify the iPhone's partitions, bootloader or recovery setup. Do not initiate shutdowns or reboots without approval: a cold boot requires Orchard over USB.
- Test audio at conservative volume and only with owner-approved sources. Do not enable unattended playback or downloads by default.

## 5. Git and GitHub

- The source repository is private during development. Do not create a public repository or publish releases without approval.
- Keep changes small, reviewable and tied to the active milestone.
- Check Git status before edits. Preserve existing owner changes.
- Do not force-push, rewrite history, delete branches, or commit secrets.
- Commit and push only when authorized by the owner. Report commit IDs and remote status when applicable.
- No need for elaborate branching or CI until the owner approves them.

## 6. Evidence and acceptance

- Distinguish observed results, assumptions and proposed work.
- Never report PASS without the evidence needed to support it.
- Record how to reproduce key tests and any failures or limitations. Hardware functionality not tested remains unverified.
- Use ordinary ASCII Markdown and avoid invisible control characters in project documents.
- Do not consume resources on speculative work, broad rewrites, large dependencies or extra agents unless explicitly requested.
