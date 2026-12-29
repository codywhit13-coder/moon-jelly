// The two databases the contest can use, with the same three functions.

// Cloudflare D1.
export const cloudflareDatabase = d1 => ({
  one: async (sql, ...values) => await d1.prepare(sql).bind(...values).first(),
  all: async (sql, ...values) => (await d1.prepare(sql).bind(...values).all()).results,
  run: async (sql, ...values) => ({ changes: (await d1.prepare(sql).bind(...values).run()).meta.changes }),
});

// The SQLite database built into Node, for tests and for hosting on an ordinary computer.
export const nodeDatabase = sqlite => ({
  one: async (sql, ...values) => sqlite.prepare(sql).get(...values) ?? null,
  all: async (sql, ...values) => sqlite.prepare(sql).all(...values),
  run: async (sql, ...values) => ({ changes: Number(sqlite.prepare(sql).run(...values).changes) }),
});
