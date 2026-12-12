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

const assessment = object({ rating: choice('needs_practice', 'developing', 'good', 'strong'), comment: text(1000) });

export const reportSchema = object({
  grammar: assessment,
  vocabulary: assessment,
  coherence: assessment,
  grammar_mistakes: list(object({ original: text(1000), correction: text(1000), explanation: text(600) }), 10),
  natural_alternatives: list(object({ original: text(1000), suggestion: text(1000), explanation: text(600) }), 8),
  encouragement: text(1000),
  next_steps: list(text(400), 5),
});
