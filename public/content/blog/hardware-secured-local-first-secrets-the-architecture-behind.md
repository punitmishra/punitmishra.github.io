---
title: "Hardware-Secured, Local-First Secrets: The Architecture Behind Vaultic"
date: 2026-12-25
category: "AI/ML"
tags: ["security", "rust", "local-first", "hardware", "architecture"]
readTime: "9 min read"
featured: true
---

# Hardware-Secured, Local-First Secrets: The Architecture Behind Vaultic

Cloud password managers are an architectural anti-pattern for engineering teams demanding zero-trust posture. When credentials live on a remote third-party server, the security boundary expands to infrastructure you do not control, governed by zero-day risks and silent API changes. 

The correct primitive is local-first, hardware-backed, and file-based. 

Building [`vaultic`](https://github.com/punitmishra/vaultic) required designing an architecture that leaves zero trace on external servers while matching the ergonomic demands of modern developer workflows. Here is the blueprint for a four-binary, Unix-socket-driven, hardware-secured secrets engine written entirely in Rust.

---

### Step 1: Threat Model First – Define the Attack Surface

Local-first secret stores are not a convenience layer; they are a security boundary you must enforce with hardware-backed keys and a disciplined IPC contract. Anything less leaks the very secret you tried to protect.

- **Adversary scope** – local user with admin rights, malicious process on the same host, and remote attacker who can compromise a companion AI tool.
- **Out-of-scope** – network-level eavesdropping (Vaultic never sends secrets off-machine) and physical theft of the SSD (mitigated by full-disk encryption).
- **Hard-bound guarantee** – the only secret that ever leaves the process is the derived vault key, protected by vetted memory limits.

> **Rule:** If you cannot list every privileged path a local attacker could take, the model is incomplete.

---

### Step 2: Reject Home-Rolled Cryptography for Vetted Primitives

Every custom cryptographic scheme fails the moment an attacker finds a timing side-channel or an improper initialization vector. Never write your own crypto.

Vaultic enforces a strict cryptographic dependency stack using audited Rust crates (`argon2`, `chacha20poly1305`, `x25519-dalek`):
- **Key Derivation:** **Argon2id** (64 MB memory-hard default) to resist GPU-accelerated brute force.
- **Authenticated Encryption:** **XChaCha20-Poly1305** for secure, nonce-misuse-resistant encryption of vault files at rest.
- **Key Exchange:** **X25519** for secure vault sharing between distinct identities without leaking plaintext master keys.

Every cryptographic primitive is isolated in the core library layer, shared uniformly across the CLI, TUI, daemon, GUI, and MCP server.

> **Rule:** If you cannot point to a peer-reviewed academic paper or an audited crate for your cryptographic primitive, delete it.

---

### Step 3: Decouple Storage from Access via a Unix-Socket Daemon

Opening encrypted files directly from every client process introduces race conditions, lock contention, and redundant password prompts. 

Vaultic uses [`vaultic-agent`](https://github.com/punitmishra/vaultic), a long-running Unix-socket daemon modeled after `ssh-agent`. It holds the unlocked vault key strictly in memory, serving client processes over a typed JSON-over-Unix-socket protocol.

- **Peer-credential auth:** The kernel supplies the client’s UID/GID; the agent validates calling process UID before servicing memory-resident keys.
- **Inactivity lock:** Forces automatic re-locking after a strict 15-minute inactivity window.
- **Graceful shutdown:** SIGTERM triggers an immediate wipe of resident memory blocks before process exit.

```rust
// Core agent connection pattern over Unix sockets
pub async fn send_agent_request(socket_path: &Path, payload: AgentRequest) -> Result<AgentResponse> {
    let mut stream = UnixStream::connect(socket_path).await?;
    let json = serde_json::to_vec(&payload)?;
    stream.write_all(&json).await?;
    // Read typed JSON response back
    ...
}
```

> **Rule:** Daemonize the key, not the database.

---

### Step 4: Architect Multi-Surface Clients on a Single Library Core

Maintaining divergent parsing logic across a CLI, GUI, and API client guarantees security drift. Vaultic compiles four distinct binaries against one shared core crate:

| Binary | Interface & Role |
|---|---|
| `vaultic` | CLI + full-screen ratatui mode (`vaultic tui`). Automatically routes through `vaultic-agent` when running. |
| `vaultic-agent` | Background Unix-socket daemon managing memory-resident vault keys. |
| `vaultic-gui` | [eframe](https://github.com/emilk/egui)/egui desktop app. Runs Argon2id locally so passwords never traverse untrusted IPC boundaries unencrypted. |
| `vaultic-mcp` | [Model Context Protocol](https://modelcontextprotocol.io/) server for AI tool integration. |

When you run `vaultic search`, the CLI checks for a live socket connection to `vaultic-agent`. If active, queries route through the socket; if inactive, it falls back to direct on-disk decryption using local credentials.

> **Rule:** Share the binary library, isolate the presentation surfaces.

---

### Step 5: Secure AI Workflows with Local Context Protocols

Passing plain-text credentials into third-party LLM chat windows is an immediate security failure. Engineers need AI assistance without leaking production secrets to remote model providers.

[`vaultic-mcp`](https://github.com/punitmishra/vaultic) implements the [Model Context Protocol](https://modelcontextprotocol.io/), allowing tools like Claude Code to query vault credentials securely via local IPC without exposing them in prompt histories or network payloads.

- **User consent prompts:** Every AI retrieval request forces an explicit human approval check via UI integration.
- **Rate limiting:** Prevents automated prompt injection loops from scraping entire vault contents.
- **Local execution:** All credential resolution happens inside the local boundary before returning redacted handles to the context window.

> **Rule:** Never let an AI model read a credential it cannot justify using locally.

---

### Step 6: Enforce Zero-Telemetry Hygiene at the Build Level

Enterprise software loves telemetry. Local-first software must reject it unconditionally.

Vaultic contains zero analytics hooks, zero crash-reporting daemons, and zero automatic update checks that phone home. If a crash occurs, it dumps a local core or panic trace directly to standard error. The directory structure on disk is entirely self-contained:

```
~/.vaultic/
├── vault.enc        # XChaCha20-Poly1305 encrypted store
├── config.toml      # Local preferences (timeouts, themes)
└── agent.sock       # Runtime IPC socket
```

> **Rule:** Telemetry is a permanent liability; local state is yours to manage.

---

### Bottom Line

True security is mechanical, not aspirational. By combining vetted Rust crypto primitives, a memory-resident Unix-socket agent, a consent-driven MCP bridge, and zero-telemetry local-first storage, Vaultic eliminates cloud attack vectors entirely. Build systems that require zero trust in the network because the machine itself is the final vault.
