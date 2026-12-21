# Crateline — Confusion

![banner](banner.jpeg)

**Difficulty: Noob tier.** The first box of **Crateline**, a new
8-tier game about software supply-chain and SCA (software composition
analysis) security — a separate ladder from
[The Halcyon Protocol](https://github.com/A3lxq?tab=repositories&q=synnefo-)
series, telling one escalating case file against "Threadcount
Software," whose own build pipeline turns out to be its biggest
liability.

This box: a real dependency-confusion vulnerability. Threadcount's CI
dashboard resolves `threadcount-render` (an internal-only package)
against both an internal index and a public mirror with no version
pinning — pip always wins on whichever side reports the higher
semantic version, no matter which index a developer meant to trust.
Publish a higher version under the same name on the public mirror and
CI really executes its declared install-hook as the real `ci-runner`
OS account, no simulation. From there: a leaked deploy credential, an
SSH foothold, and a `sudo pip3` GTFOBins privilege escalation to root.
10 real flags, no decoys.

## Running it

This box is built and provisioned per-team by
[ctf-orchestrator](https://github.com/A3lxq/CTF-orchestrator) (Docker
or Kubernetes backend) — this repo holds the box's own source
(`docker/Dockerfile`, `docker/app.py`, `docker/entrypoint.sh`, the
per-team `CTF_SECRET`/HMAC flag scheme) which the orchestrator pulls
in as a git submodule under its own
`boxes-src/crateline-noob-confusion/`.

To build and run it standalone for testing:
```bash
cd docker
docker build -t ctf-boxes/crateline-noob-confusion:latest .
docker run -d -e CTF_SECRET=<any-string> -p 22:22 -p 8000:8000 \
    ctf-boxes/crateline-noob-confusion:latest
```

## More

- [`STORY.md`](STORY.md) — the in-universe case file
