// The two databases the contest can use, with the same functions. Each statement is a list: the SQL, then its values.
// `batch` runs several statements as one: either all of them are saved or none is.

// Cloudflare D1.
export function cloudflareDatabase(d1) {
  const prepare = ([sql, ...values]) => d1.prepare(sql).bind(...values);
  return {
    one: async (...statement) => await prepare(statement).first(),
    all: async (...statement) => (await prepare(statement).all()).results,
    run: async (...statement) => ({ changes: (await prepare(statement).run()).meta.changes }),
    batch: async statements => (await d1.batch(statements.map(prepare))).map(({ meta }) => ({ changes: meta.changes })),
  };
}

// The SQLite database built into Node, for tests and for hosting on an ordinary computer.
export function nodeDatabase(sqlite) {
  const run = ([sql, ...values]) => ({ changes: Number(sqlite.prepare(sql).run(...values).changes) });
  return {
    one: async (sql, ...values) => sqlite.prepare(sql).get(...values) ?? null,
    all: async (sql, ...values) => sqlite.prepare(sql).all(...values),
    run: async (...statement) => run(statement),
    async batch(statements) {
      sqlite.exec("BEGIN");
      try {
        const results = statements.map(run);
        sqlite.exec("COMMIT");
        return results;
      } catch (error) {
        sqlite.exec("ROLLBACK");
        throw error;
      }
    },
  };
}
