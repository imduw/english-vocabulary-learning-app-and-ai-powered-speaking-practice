import type { Schema } from '../ai.schema';

const object = (properties: Record<string, Schema>): Schema =>
  ({ type: 'object', properties, required: Object.keys(properties), additionalProperties: false });
const list = (items: Schema, maxItems: number): Schema => ({ type: 'array', items, minItems: 0, maxItems });
const text = (maxLength: number): Schema => ({ type: 'string', maxLength });
const choice = (...values: string[]): Schema => ({ type: 'string', enum: values });

export const turnSchema = object({
  message: text(1000),
  correction: {
    ...object({ category: choice('grammar', 'vocabulary', 'coherence'), original: text(1000), suggestion: text(1000), explanation: text(600) }),
    type: ['object', 'null'],
  },
  suggest_end: { type: 'boolean' },
});

const assessment = object({ rating: choice('needs_practice', 'developing', 'good', 'strong'), comment: text(160) });

export const reportSchema = object({
  grammar: assessment,
  vocabulary: assessment,
  coherence: assessment,
  grammar_mistakes: list(object({ original: text(300), correction: text(300), explanation: text(180) }), 2),
  natural_alternatives: list(object({ original: text(300), suggestion: text(300), explanation: text(180) }), 1),
  encouragement: text(200),
  next_steps: list(text(120), 2),
});
