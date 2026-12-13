import type { Schema } from '../ai.schema';

const object = (properties: Record<string, Schema>): Schema =>
  ({ type: 'object', properties, required: Object.keys(properties), additionalProperties: false });
const text = (maxLength: number): Schema => ({ type: 'string', maxLength });
const list = (items: Schema, minItems: number, maxItems: number): Schema =>
  ({ type: 'array', items, minItems, maxItems });

export const scenarioSchema = object({
  title: text(50),
  context: text(700),
  ai_role: text(100),
  learner_role: text(100),
  goal: text(400),
  talking_points: list(text(120), 2, 6),
  opening_approach: text(500),
});
