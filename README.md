# crevice

Reads an OCaml project's typed trees (`.cmt`) and prints, for every top-level function, where it is and what the names in its body
resolve to. Nothing is guessed from the text: the compiler has already resolved every name.

It is one of the tools before [Chicomecoatl](https://github.com/Crux-xurC/chicomecoatl), which joins its output to
[Xipe Totec](https://github.com/Crux-xurC/xipe_totec)'s tables. crevice itself knows nothing of Xipe Totec.

## Use

```
nix develop
dune build
dune exec -- crevice <project root>     # the project must be built: its .cmt files under _build/default
```

One JSON object a line:

```json
{"source":"lib/calc.ml","module":"Sample__Calc","name":"clamp",
 "extent":{"start":{"line":3,"col":0,"offset":80},"end":{"line":6,"col":8,"offset":153}},
 "type":"'a -> 'a -> 'a -> 'a",
 "names":[{"name":"Stdlib.<","kind":"value"},{"name":"Stdlib.>","kind":"value"}]}
```

| Field | Meaning |
|---|---|
| `source` | the source file, relative to the dune workspace's root |
| `module` | the compiled module's name (`Sample__Calc` for `calc.ml` in the library `sample`) |
| `name` | the function: a top-level `let` binding a plain name. Nested modules are not read |
| `extent` | where the binding starts and ends: line, column, and `offset` (characters from the file's start, the unit coverage tools use) |
| `type` | the type the compiler inferred, printed |
| `names` | the names the body uses that cross its boundary, in order of first appearance: `value` (another module's value, by its resolved path), `own` (a top-level function of the same file, recursive calls included), `constructor` (with its type's path; in expressions and in patterns). Arguments and local `let`s are left out |

crevice does not build the project, and reads the last build: after changing the source, build again.

## Tests

```
dune test
```

The tests read the `.cmt` of `test/fixture/calc.ml`, compiled as part of crevice's own build.

## Requirements

The OCaml that wrote the `.cmt` files: a `.cmt` is read only by the same version of the compiler. The flake pins the same nixpkgs as
Chicomecoatl and Xipe Totec (OCaml 5.4.1).
