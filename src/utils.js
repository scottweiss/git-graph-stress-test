// Charlie's utilities
function add(a, b) { return Number(a) + Number(b); }
function subtract(a, b) { return Number(a) - Number(b); }
function multiply(a, b) { return Number(a) * Number(b); }
function divide(a, b) {
  if (b === 0) throw new Error("Division by zero");
  return Number(a) / Number(b);
}
module.exports = { add, subtract, multiply, divide };
