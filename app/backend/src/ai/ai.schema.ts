/**
 * PROVISIONAL response schemas (ai-specification.md sections 5 and 10: the team
 * has not approved a JSON Schema yet). Each object is sent to Gemini and used to
 * validate its reply, so changing a field is a one-place edit.
 */
export interface Schema {
  type: 'object' | 'array' | 'string' | 'boolean' | ['object' | 'string', 'null'];
  properties?: Record<string, Schema>;
  required?: string[];
  additionalProperties?: false;
  items?: Schema;
  minItems?: number;
  maxItems?: number;
  enum?: string[];
  /** Enforced locally only; not sent to Gemini. */
  maxLength?: number;
}

const object = (properties: Record<string, Schema>): Schema =>
  ({ type: 'object', properties, required: Object.keys(properties), additionalProperties: false });
const list = (items: Schema, minItems: number, maxItems: number): Schema => ({ type: 'array', items, minItems, maxItems });
const text = (maxLength = 2000): Schema => ({ type: 'string', maxLength });
const nullableText: Schema = { type: ['string', 'null'], maxLength: 2000 };
const nullable = (schema: Schema): Schema => ({ ...schema, type: ['object', 'null'] });

export const explanationSchema = object({
  entries: list(object({
    part_of_speech: nullableText,
    definition: nullableText,
    translation: nullableText,
    pronunciation: nullable(object({ ipa: nullableText })),
    cefr_level: nullableText,
    etymology: nullableText,
    collocations: list(text(300), 0, 12),
    mnemonic: nullableText,
    nuance: nullableText,
  }), 0, 8),
});

export const examplesSchema = object({
  examples: list(object({
    segments: list(object({ text: text(500), highlight: { type: 'boolean' } }), 1, 20),
    translation: text(),
    grammar_point: nullableText,
  }), 3, 5),
});

export const roleplaySchema = object({
  turn: object({
    message: text(),
    correction: nullable(object({ original: text(), suggestion: text(), explanation: text() })),
  }),
  is_completed: { type: 'boolean' },
  feedback: nullable(object({ grammar: text(), vocabulary: text(), relevance: text(), suggestions: list(text(500), 0, 10) })),
});

export function matches(schema: Schema, value: unknown): boolean {
  const [type, orNull] = Array.isArray(schema.type) ? schema.type : [schema.type, undefined];
  if (value === null) return orNull === 'null';
  if (type === 'array') {
    return Array.isArray(value) && value.length >= (schema.minItems ?? 0) && value.length <= (schema.maxItems ?? Infinity)
      && value.every(item => matches(schema.items!, item));
  }
  if (type === 'object') {
    if (typeof value !== 'object' || Array.isArray(value)) return false;
    const record = value as Record<string, unknown>;
    return Object.keys(record).every(key => Object.hasOwn(schema.properties!, key))
      && schema.required!.every(key => Object.hasOwn(record, key) && matches(schema.properties![key]!, record[key]));
  }
  if (type === 'boolean') return typeof value === 'boolean';
  return typeof value === 'string' && value.length <= (schema.maxLength ?? Infinity)
    && (!schema.enum || schema.enum.includes(value));
}

/** Copy of a schema without the keywords Gemini does not document as supported. */
export function providerSchema(schema: Schema): object {
  const { maxLength: _local, properties, items, ...rest } = schema;
  return {
    ...rest,
    ...(properties ? { properties: Object.fromEntries(Object.entries(properties).map(([key, child]) => [key, providerSchema(child)])) } : {}),
    ...(items ? { items: providerSchema(items) } : {}),
  };
}
