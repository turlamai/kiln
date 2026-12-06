# Developer experience contract

Owner direction: human-friendly, agent-native, engineering-grade from the beginning. This is a design and release contract, not a claim that public interfaces exist.

## Shared operations

Use one reusable Racket core for CLI, library and any future MCP adapter. Separate human formatting from structured results. Public capabilities must be discoverable without guessing commands. Support noninteractive execution, explicit inputs and deterministic exit statuses. Version JSON schemas, document compatibility and test success, rejection and tool failure. Keep logs separate from machine output. Do not invent diagnostic codes or claim source locations until implemented; diagnostics should carry stable codes, precise provenance where known, actionable remediation and documentation IDs. Mark unsupported, experimental and unverified capabilities distinctly.

## Hardware boundaries

Planning and discovery are read-only by default. Flashing, erase, reset, memory/register writes and debug actions that change device state require explicit intent, target identity and authorization. Dry runs must not mutate hardware. Never silently select a board or claim qualification. Keep resources, ABI and linker decisions inspectable. MCP, if introduced, wraps existing operations with the same contracts rather than introducing another compiler.

## Documentation

Use Racket-native Scribble as the authoritative public API reference: defmodule, defproc and defstruct where applicable, contracts, examples, cross-references and indexes. Organize Guide, Reference, Toolchain, SDK, Internals, Cookbook and Troubleshooting as the supported surface grows. Maintain matching English and Chinese user journeys. Keep README concise, publish honest capability status, and provide agent-oriented navigation and machine-readable interface descriptions derived from canonical contracts where practical. An llms.txt index is navigation, not a second specification.

## Acceptance

Each public operation needs a documented invocation, tested positive and negative examples, a reusable core, explicit error behavior and appropriate machine-readable contracts. Stable releases additionally require clean onboarding on supported hosts, API documentation coverage, example execution in CI, CLI help/discovery, compatibility checks and reproducible build evidence. Never present planned commands as available. Documentation build success alone is insufficient.

## Current scope

Internal trusted-source compiler experiments are not a stable CLI, SDK, MCP server or board support promise. Complete feasibility and review evidence before expanding the supported surface.
