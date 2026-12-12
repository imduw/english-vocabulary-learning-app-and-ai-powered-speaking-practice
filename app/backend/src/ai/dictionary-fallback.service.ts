import { Injectable } from '@nestjs/common';
import { open, readFile } from 'node:fs/promises';
import { join } from 'node:path';

// WordNet 3.1 database (Princeton WordNet license), shipped by wordnet-db.
const directory: string = (require('wordnet-db') as { path: string }).path;
const PARTS = { noun: 'noun', verb: 'verb', adj: 'adjective', adv: 'adverb' } as const;
type Part = keyof typeof PARTS;
interface Index { offsets: number[]; tagged: number }

const SENSES_PER_PART = 2;
const MAX_ENTRIES = 4;

/**
 * Basic English-only dictionary data for when Gemini is unavailable. WordNet has
 * no Vietnamese, IPA, CEFR level or collocations, so those stay null or empty.
 */
@Injectable()
export class DictionaryFallback {
  private index?: Promise<Map<Part, Map<string, Index>>>;

  async lookup(word: string) {
    const lemma = word.toLowerCase().replace(/ /g, '_');
    const index = await (this.index ??= this.load());
    const found = (Object.keys(PARTS) as Part[])
      .flatMap(part => { const entry = index.get(part)!.get(lemma); return entry ? [{ part, ...entry }] : []; })
      // Parts of speech with more corpus-tagged senses are the more common use.
      .sort((a, b) => b.tagged - a.tagged);
    const senses = found.flatMap(({ part, offsets }) => offsets.slice(0, SENSES_PER_PART).map(offset => ({ part, offset })));
    return Promise.all(senses.slice(0, MAX_ENTRIES).map(async ({ part, offset }) => ({
      part_of_speech: PARTS[part],
      definition: await this.definition(part, offset),
      translation: null, pronunciation: null, cefr_level: null, etymology: null,
      collocations: [] as string[], mnemonic: null, nuance: null,
    })));
  }

  private async load() {
    return new Map(await Promise.all((Object.keys(PARTS) as Part[]).map(async part => {
      const lemmas = new Map<string, Index>();
      for (const line of (await readFile(join(directory, `index.${part}`), 'utf8')).split('\n')) {
        if (!line || line.startsWith(' ')) continue; // License header.
        // lemma pos synset_cnt p_cnt [symbols] sense_cnt tagsense_cnt offsets
        const fields = line.trim().split(' ');
        const count = Number(fields[2]);
        lemmas.set(fields[0]!, { offsets: fields.slice(-count).map(Number), tagged: Number(fields[fields.length - count - 1]) });
      }
      return [part, lemmas] as const;
    })));
  }

  private async definition(part: Part, offset: number): Promise<string> {
    const file = await open(join(directory, `data.${part}`));
    try {
      const buffer = Buffer.alloc(16384);
      const { bytesRead } = await file.read(buffer, 0, buffer.length, offset);
      const line = buffer.toString('utf8', 0, bytesRead).split('\n', 1)[0]!;
      // The gloss is the definition followed by quoted examples.
      return line.slice(line.indexOf('|') + 1).split('; "')[0]!.trim();
    } finally { await file.close(); }
  }
}
