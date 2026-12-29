---
title: "Terminal-Native Parametric CAD: How Caliper Keeps Real Geometry in Std-Only Rust"
date: 2026-12-29
category: Rust
tags:
  - Rust
  - CAD
  - CLI
  - AI
  - Systems
readTime: "7 min read"
featured: true
---

# Terminal-Native Parametric CAD: How Caliper Keeps Real Geometry in Std-Only Rust

CAD does not belong in a browser tab eating four gigabytes of RAM. It belongs in a text file, version-controlled with Git, scriptable in the terminal, and compilable without a heavy dependency tree. Building a parametric solid modeler from scratch in pure Rust—using only the standard library—forces you to solve hard geometry problems without leaning on opaque crates or bloated third-party wrappers.

This is the exact engineering playbook behind [caliper](https://github.com/calipercad/caliper): a zero-dependency, terminal-native CAD toolkit that parses a custom command language, solves geometric constraints, runs an inspect-run-repair loop with Claude via raw `curl`, and exports machine-ready manufacturing files.

---

## 1. Zero External Dependencies Means Zero Supply-Chain Risk

When you build an enterprise-grade engineering tool, every dependency you pull in is a liability: a potential supply-chain vector, a breaking change waiting in a minor release, or a compilation bottleneck. [caliper](https://github.com/calipercad/caliper) enforces a strict `std`-only rule for its geometry kernel and binary. 

The architecture relies entirely on Rust's standard library for collections, math, file I/O, and string manipulation. External interactions are strictly delegated to ubiquitous system binaries at the edges—such as shelling out to `curl` for AI generation and using `stty` for the live TUI's raw mode.

- **No crates.io supply chain:** The entire kernel compiles offline with zero build-time downloads.
- **Auditable codebase:** Every line of CSG, intersection testing, and boolean math lives in the repository.
- **Edge-only integration:** System utilities handle terminal raw mode and HTTP requests without heavy async runtimes.

> **Rule:** Every dependency you omit is a bug you will never have to debug.

---

## 2. Exact-Integer 2D Booleans and Robust CSG

Floating-point inaccuracies will silently corrupt CAD geometry. A tiny rounding error in a vertex calculation turns into a non-manifold mesh, rendering a 3D export unprintable or a laser-cutter path invalid. 

[caliper](https://github.com/calipercad/caliper) avoids floating-point drift in its 2D operations by utilizing exact-integer geometry processing before projecting into 3D Constructive Solid Geometry (CSG). The engine performs boolean unions, intersections, and subtractions with deterministic precision, feeding the resulting profiles into a robust BSP (Binary Space Partitioning) mesh CSG pipeline.

- **Deterministic primitives:** 2D operations run on exact-integer coordinate spaces to eliminate sliver polygons.
- **Manifold verification:** 3D outputs (`subtract`, `union`, `intersect`) undergo strict manifold validation before export.
- **Operations:** Supports 2D/3D fillets, chamfers, polygon offsets, insets, shells, and TrueType outline text parsing.

```rust
// Example: Core CSG node evaluation in caliper's std-only engine
pub enum CsgNode {
    Primitive(Mesh),
    Union(Box<CsgNode>, Box<CsgNode>),
    Subtract(Box<CsgNode>, Box<CsgNode>),
    Intersect(Box<CsgNode>, Box<CsgNode>),
}
```

> **Rule:** If your geometry engine relies on floating-point tolerance hacks, your export files are already broken.

---

## 3. Parametric Design via a Dedicated Constraint Solver

Static designs are dead designs. Real engineering requires parameters, variables, and geometric relations that update downstream dimensions automatically when a single variable changes.

[caliper](https://github.com/calipercad/caliper) pairs its text-based `.cad` scripting language with a dedicated 2D constraint solver. You define variables using `set` and reference them via `${…}` expressions, or declare geometric constraints (`sketch`, `constrain`, `solve`) where the solver computes positions based on relations like perpendicularity, equality, and fixed distances.

- **Variable-driven parameters:** Drive bore diameters, plate thicknesses, and hole patterns from top-level declarations.
- **Constraint loops:** The solver iteratively resolves geometric degrees of freedom until constraints are satisfied.
- **Diffable code:** Every `.cad` file is pure text, making design reviews as simple as reading a git diff.

> **Rule:** If you cannot view your design changes in a standard git diff, your file format is hostile to engineering workflows.

---

## 4. Zero-HTTP-Deps AI Copilot with Inspect-Run-Repair Loops

Most AI coding assistants rely on massive SDKs and heavy HTTP client libraries. [caliper](https://github.com/calipercad/caliper) implements its AI copilot with zero HTTP dependencies by invoking `curl` directly and parsing the JSON response using a custom, lightweight `std`-only reader—bypassing `jq` entirely.

When you run `ai "a 24-tooth gear with a 5mm bore, 6mm thick"`, the tool initiates an automated inspect-run-repair loop with Claude. It generates the script, attempts compilation in the local engine, reads stderr on failure, feeds the error back to the model, and loops until valid geometry emerges.

- **Zero-weight transport:** Relies on system `curl` to talk to LLM endpoints.
- **Manual JSON parsing:** A custom zero-dependency parser extracts the generated command payload without external crates.
- **Autonomous error correction:** Compilation failures are fed directly back into the prompt context for self-healing scripts.

> **Rule:** Never pull in an async HTTP client stack when a system process invocation and a lightweight parser will do.

---

## 5. Parameterized Engineering Skills and Round-Trip Formats

Reinventing standard mechanical parts is a waste of engineering time. [caliper](https://github.com/calipercad/caliper) ships with 25 built-in parametric skills—including gears, sprockets, pulleys, cams, gridfinity bins, enclosures, knobs, monograms, box templates, and living hinges—driven by real engineering formulas.

Once generated or scripted, the engine round-trips the real world through robust import and export pipelines. You can watch a `.cad` file for live changes (`watch`), preview designs in crisp braille line art inside the terminal or via the interactive TUI (`cad tui`), and export production-ready artifacts.

- **Engineering math generators:** Sprockets and gears generated via true pitch-diameter calculations, not rough approximations.
- **Universal exports:** Export directly to SVG, PDF, DXF, G-code (with G2/G3 arc interpolation), STL (ASCII + binary), and OBJ.
- **Interactive TUI:** Orbit designs using arrow keys in a terminal pane powered by raw mode.

> **Rule:** A CAD tool is only as good as the physical machine it can feed without manual cleanup.

---

## Bottom Line

Caliper proves that complex spatial math, constraint solving, and LLM orchestration do not require a browser engine or a bloated dependency tree. By keeping the core in `std`-only Rust and pushing system integration to the absolute edges, you get a blisteringly fast, auditable, and scriptable CAD environment that runs anywhere a terminal lives.
