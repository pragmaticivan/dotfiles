# Design red flags

Assume the next contributor is an agent that sees only the files it opened, copies the nearest example, and takes the shortest path that compiles. A red flag is a reason to revise or reject a shape.

| Red flag | Sign | Prefer |
|---|---|---|
| Shallow module | Callers combine several methods for one operation, or options expose internal stages | A small interface that hides much behavior |
| Information leakage | One representation or protocol detail appears in two modules, or wire types are public | Parse into domain types behind the interface |
| Temporal decomposition | Modules follow the order of execution: load, validate, save | Modules that own a piece of knowledge |
| Pass-through method | A method forwards the same arguments to another one | Delete the layer, unless it adds policy or adaptation |
| Split ownership | Two modules write the same state or keep a copy of it | One owner that the others ask |
| Two ways to do one task | An agent copies the first way it finds | Keep one, and move the callers in the same change |
| Importable internals | A caller can import what the module hides | Make that import fail the build |
| Hand-synced list | A new item needs an edit in two places | Derive one list from the other, or fail the build on a mismatch |
| Wide observable surface | Order, error text, or timing is exposed but not stated | Expose only what you will keep |
| No way to remove | No answer for how callers leave this interface, or two versions live side by side | One version, with a migration path |
