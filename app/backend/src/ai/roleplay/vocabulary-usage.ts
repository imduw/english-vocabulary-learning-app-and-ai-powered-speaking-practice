/**
 * Decides which flashcard words the learner actually wrote. Deterministic on
 * purpose: the model's own claim about word usage is never trusted. It covers
 * regular inflections and common irregular forms, not derived words.
 */
const IRREGULAR = Object.fromEntries(`
be am is are was were been being|have has had having|do does did done doing|go goes went gone|get got gotten
make made|take took taken|come came|see saw seen|know knew known|think thought|give gave given|find found
tell told|become became|leave left|feel felt|bring brought|begin began begun|keep kept|hold held|write wrote written
stand stood|hear heard|let letting|mean meant|meet met|run ran|pay paid|sit sat|speak spoke spoken|lie lay lain
lead led|read|grow grew grown|lose lost|fall fell fallen|send sent|build built|understand understood|draw drew drawn
break broke broken|spend spent|cut|rise rose risen|drive drove driven|buy bought|wear wore worn|choose chose chosen
eat ate eaten|drink drank drunk|sleep slept|swim swam swum|fly flew flown|forget forgot forgotten|catch caught
teach taught|fight fought|seek sought|sell sold|win won|sing sang sung|throw threw thrown|shake shook shaken
steal stole stolen|wake woke woken|ride rode ridden|hide hid hidden|bite bit bitten|hang hung|dig dug|stick stuck
swing swung|child children|person people|man men|woman women|foot feet|tooth teeth|mouse mice|good better best
bad worse worst`.split(/[|\n]/).filter(Boolean).map(group => { const [base, ...rest] = group.trim().split(' '); return [base!, rest]; })) as Record<string, string[]>;

export function forms(word: string): Set<string> {
  const result = new Set([word, ...(Object.hasOwn(IRREGULAR, word) ? IRREGULAR[word]! : [])]);
  if (!/^[a-z]{2,}$/.test(word)) return result;
  const add = (...values: string[]) => values.forEach(value => result.add(value));
  if (/[^aeiou]y$/.test(word)) add(`${word.slice(0, -1)}ies`, `${word.slice(0, -1)}ied`, `${word}ing`);
  else if (word.endsWith('ie')) add(`${word}s`, `${word}d`, `${word.slice(0, -2)}ying`);
  else if (word.endsWith('e')) add(`${word}s`, `${word}d`, /(ee|oe|ye)$/.test(word) ? `${word}ing` : `${word.slice(0, -1)}ing`);
  else {
    add(/(s|x|z|ch|sh|o)$/.test(word) ? `${word}es` : `${word}s`);
    const doubles = /^[^aeiou]*[aeiou][^aeiouwxy]$/.test(word) || /[^aeiou][aeiou][^aeiouwxy]$/.test(word);
    // Short words double (stop, stopped). Longer ones depend on stress, so accept both.
    if (doubles) add(`${word}${word.at(-1)}ed`, `${word}${word.at(-1)}ing`);
    if (!doubles || word.length > 4) add(`${word}ed`, `${word}ing`);
  }
  return result;
}

const tokens = (value: string) => value.normalize('NFC').toLowerCase().replace(/[’]/g, "'").match(/[\p{L}\p{N}]+(?:['-][\p{L}\p{N}]+)*/gu) ?? [];

/** Occurrences of a word or phrase in one message. */
export function occurrences(target: string, message: string): number {
  const wanted = tokens(target);
  if (!wanted.length) return 0;
  // In a phrase only the ends inflect: "took off", "bus stops".
  const allowed = wanted.map((word, i) => i === 0 || i === wanted.length - 1 ? forms(word) : new Set([word]));
  const found = tokens(message);
  let count = 0;
  for (let start = 0; start + allowed.length <= found.length; start++) {
    if (allowed.every((set, i) => set.has(found[start + i]!.replace(/'s$/, '')) || set.has(found[start + i]!))) count++;
  }
  return count;
}
