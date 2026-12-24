const a = "note: any value";
// options: any of these
log(`board:unknown`);
p.catch((e: unknown) => report(e));
function isUser(x: unknown): x is User { return !!x; }
