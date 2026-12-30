// A short name must not hide a TLA+ word or an operator of a module that the compiled spec extends.
const TAKEN = new Set(
  `ASSUME ASSUMPTION AXIOM CASE CHOOSE CONSTANT CONSTANTS DOMAIN ELSE ENABLED EXCEPT EXTENDS IF IN
  INSTANCE LET LOCAL MODULE OTHER SF_ SUBSET THEN THEOREM UNCHANGED UNION VARIABLE VARIABLES WF_ WITH
  TRUE FALSE BOOLEAN STRING LAMBDA ACTION HAVE HIDE NEW OBVIOUS OMITTED PICK PROOF PROVE QED STATE
  SUFFICES TAKE TEMPORAL USE WITNESS BY DEF DEFINE DEFS LEMMA PROPOSITION COROLLARY RECURSIVE
  Int Nat Seq Len Append Head Tail SubSeq SelectSeq IsFiniteSet Cardinality Print PrintT Assert
  JavaTime TLCGet TLCSet Permutations SortSeq RandomElement Any ToString TLCEval Gen Guess Skolem
  Expand ConstCardinality ApaFoldSet ApaFoldSeqLeft FunAsSeq SetAsFun MkSeq Repeat Variant UNIT
  VariantTag VariantFilter VariantGetUnsafe VariantGetOrElse`.split(/\s+/),
);

/** Maps each name that Quint wrote as `main_module_name` to the name in the Quint source. */
export function shortNames(tla: string, source: string, main: string): Map<string, string> {
  const modules = new Set<string>();
  for (const [, name] of source.matchAll(/\b(?:module|import|as)\s+(\w+)/g)) modules.add(name);
  const full = new Set(tla.match(new RegExp(`\\b${main}_\\w+`, "g")));
  const taken = new Set(TAKEN);
  for (const [, name] of tla.matchAll(/^(\w+)(?:\(.*\))? ==/gm)) if (!full.has(name)) taken.add(name);

  const owners = new Map<string, string[]>();
  for (const name of full) {
    let short = name.slice(main.length + 1);
    for (const m of modules) if (short.startsWith(`${m}_`)) short = short.slice(m.length + 1);
    owners.set(short, [...(owners.get(short) ?? []), name]);
  }
  const names = new Map<string, string>();
  for (const [short, [name, ...others]] of owners)
    if (!others.length && !taken.has(short) && /^[A-Za-z]/.test(short)) names.set(name, short);
  return names;
}
