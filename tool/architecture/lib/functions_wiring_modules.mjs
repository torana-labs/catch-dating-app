// What a wiring module (functions/src/entries/<area>/wiring/<name>.ts) may contain.
//
// A wiring module is where a deployed endpoint is given functions from
// contexts its handler may not import. It may see every context, so it must
// not become a place to write rules: it holds imports and constants only
// (the endpoint and the dependency objects handed to it), and the functions
// in those objects only call something. Anything that decides, loops, names a
// collection or opens a transaction belongs in a context, where the order
// and writer checks see it.
import {loadTypescript} from "./functions_collection_writes.mjs";

const databaseMembers = new Set(["collection", "collectionGroup", "doc", "runTransaction", "batch", "bulkWriter"]);

// [{line, reason}] for one module; empty when it only wires.
export function wiringLogic({file, text, ts = loadTypescript()}) {
  const source = ts.createSourceFile(file, text, ts.ScriptTarget.Latest, true);
  const problems = [];
  const report = (node, reason) => problems.push({
    line: source.getLineAndCharacterOfPosition(node.getStart()).line + 1, reason});
  const decisions = new Map([
    [ts.SyntaxKind.IfStatement, "an if statement"],
    [ts.SyntaxKind.ConditionalExpression, "a conditional"],
    [ts.SyntaxKind.SwitchStatement, "a switch"],
    [ts.SyntaxKind.ForStatement, "a loop"],
    [ts.SyntaxKind.ForInStatement, "a loop"],
    [ts.SyntaxKind.ForOfStatement, "a loop"],
    [ts.SyntaxKind.WhileStatement, "a loop"],
    [ts.SyntaxKind.DoStatement, "a loop"],
    [ts.SyntaxKind.TryStatement, "a try statement"],
    [ts.SyntaxKind.ThrowStatement, "a throw"],
  ]);
  for (const statement of source.statements) {
    if (ts.isImportDeclaration(statement)) continue;
    if (ts.isVariableStatement(statement) &&
        (statement.declarationList.flags & ts.NodeFlags.Const) !== 0) continue;
    report(statement, "declares something other than a constant");
  }
  const visit = (node) => {
    const decision = decisions.get(node.kind);
    if (decision) report(node, `contains ${decision}`);
    if (ts.isPropertyAccessExpression(node) && databaseMembers.has(node.name.text) &&
        ts.isCallExpression(node.parent) && node.parent.expression === node) {
      report(node, `calls .${node.name.text}()`);
    }
    if (ts.isFunctionExpression(node) || ts.isMethodDeclaration(node) ||
        (ts.isArrowFunction(node) && ts.isBlock(node.body) && node.body.statements.length > 1)) {
      report(node, "holds a function with a body; write it as one call");
    }
    ts.forEachChild(node, visit);
  };
  visit(source);
  return problems;
}
