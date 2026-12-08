// Node-only fast checks of the exact adapter shipped in the app. No npm install needed.
const assert=require('node:assert/strict');
const n=require('../App/Resources/CAS/nerdamer.js');
const cas=require('../App/Resources/CAS/adapter.js');
let count=0;
function evaluate(s,exact=true){return cas.evaluate(n,s,exact);}
function equal(s,want){assert.equal(evaluate(s).text,want,s);count++;}
function near(s,want){assert.ok(Math.abs(Number(evaluate(s).text)-want)<1e-8,s);count++;}
function rejects(s){assert.throws(()=>evaluate(s),undefined,s);count++;}
equal('x+x','2*x');
equal('expand((x+1)^3)','1+3*x+3*x^2+x^3');
equal('simplify((x^2-1)/(x-1))','1+x');
equal('expand(factor(x^2-1))','-1+x^2');
equal('subst(x^2+1,x,3)','10');
equal('limit(sin(x)/x,x,0)','1');
equal('diff(integrate(x^2,x),x)','x^2');
equal('simplify(diff(integrate(x^2*sin(x),x),x)-x^2*sin(x))','0');
equal('integrate(x^2,x,0,1)','1/3');
equal('integrate(x^2,x,1,0)','-1/3');
equal('integrate(sin(x),x,0,pi)','2');
near('nint(exp(-x^2),x,0,1)',0.7468241328124271);
near('nint(sin(128*pi*x)^2,x,0,1)',0.5);
assert.ok(evaluate('integrate(sin(x^x),x)').warnings.some(w=>w.includes('unevaluated')));count++;
equal('matrix([1,2],[3,4])+matrix([4,3],[2,1])','matrix([5, 5], [5, 5])');
equal('matrix([1,2],[3,4])^2','matrix([7, 10], [15, 22])');
equal('transpose(matrix([1,2,3],[4,5,6]))','matrix([1, 4], [2, 5], [3, 6])');
equal('invert(matrix([1,2],[3,4]))*matrix([1,2],[3,4])','matrix([1, 0], [0, 1])');
assert.equal(n('simplify(('+evaluate('det(matrix([a,b],[c,d]))').text+')-(a*d-b*c))').text(),'0');count++;
equal('rref(matrix([1,2,3],[2,4,6]))','matrix([1, 2, 3], [0, 0, 0])');
equal('rank(matrix([1,2],[2,4]))','1');
equal('linsolve([x+y=3,x-y=1],[x,y])','[{x => 2, y => 1}]');
assert.ok(evaluate('solve(x^3-1,x)').text.includes('3^(1/2)*i'));count++;
assert.ok(evaluate('matrix([1/3,pi])',false).approximate);count++;
assert.ok(evaluate('matrix([0.1,1])').approximate);count++;
for(const s of ['invert(matrix([1,2],[2,4]))','matrix([1,2],[3])','matrix([1,2])*matrix([1,2])',
 'integrate(1/x,x,-1,1)','nint(1/(x-0.1),x,-1,1)','nint(sqrt(x),x,-1,1)',
 'nint(tan(x),x,0,pi)','nint(x+y,x,0,1)','nint(x,x,0,infinity)','imatrix(9)',
 'imatrix(2+2)','2^1000000','unknown(x)','x:=1','while(1)','x; x','[1,2)',
 'linsolve([x^2=1],[x])','solve([x+y=3,x-y=1],[x,y])','fetch(x)'])rejects(s);
console.log(`${count} CAS adapter checks passed`);
// Improper-integral results are established by analytic endpoint rules, not cutoffs.
equal('integrate(exp(-x),x,0,infinity)','1');
equal('integrate(exp(-x),x,0,∞)','1');
equal('integrate(1/sqrt(x),x,0,1)','2');
equal('integrate(1/sqrt(1-x),x,0,1)','2');
equal('integrate(1/sqrt(abs(x)),x,-1,1)','4');
equal('integrate(exp(x),x,-Infinity,0)','1');
equal('integrate(1/(1+x^2),x,-Infinity,Infinity)','pi');
equal('integrate(1/(1+x^2),x,Infinity,-Infinity)','-pi');
equal('integrate(1/x^2,x,1,Infinity)','1');
equal('integrate(x*exp(-x),x,0,Infinity)','1');
equal('integrate(x^2*exp(-x),x,0,Infinity)','2');
equal('integrate(log(x),x,0,1)','-1');
equal('integrate(abs(x)*exp(-x^2),x,-Infinity,Infinity)','1');
near('nint(exp(-x),x,0,Infinity)',1);
for(const s of ['integrate(1/x,x,0,1)','integrate(1/x,x,-1,1)',
 'integrate(1/x^2,x,-1,1)','integrate(1/(x-0.1)^2,x,0,1)',
 'integrate(x/(1+x^2),x,-Infinity,Infinity)','integrate(exp(x),x,0,Infinity)',
 'integrate(1/x,x,1,Infinity)']){
 assert.throws(()=>evaluate(s),/Divergent improper integral/,s);count++;
}
for(const s of ['integrate(exp(-x^2),x,0,Infinity)','integrate(sin(x),x,0,Infinity)',
 'integrate(1/(1+x^3),x,0,Infinity)']){
 assert.throws(()=>evaluate(s),/Convergence unresolved/,s);count++;
}
assert.throws(()=>evaluate('integrate(1/sqrt(x),x,-1,1)'),/Real integral undefined/);count++;
assert.ok(evaluate('integrate(1/sqrt(abs(x)),x,-1,1)').warnings.some(w=>w.includes('Split at 0')));count++;
equal('integrate((x-1)/(x-1),x,0,2)','2');
equal('integrate(exp(-2*x+3),x,0,Infinity)','(1/2)*e^3');
equal('integrate(1/x^2,x,-Infinity,-1)','1');
equal('integrate(x^(-3/2),x,1,Infinity)','2');
assert.throws(()=>evaluate('integrate(1/(x^2-2),x,0,2)'),/Convergence unresolved/);count++;
assert.ok(evaluate('integrate(exp(-x),x,0,inf)').inputLatex.includes('\\infty'));count++;
console.log(`${count} total CAS adapter checks passed including improper integrals`);

// Shared values apply to coefficients, never bound solve/integration variables.
assert.equal(cas.evaluate(n,'2gain+1',true,{gain:'3'}).text,'7');
assert.equal(cas.evaluate(n,'solve(gain*x=12,x)',true,{gain:'3',x:'99'}).text,'{4}');
assert.equal(cas.evaluate(n,'diff(gain*x^2,x)',true,{gain:'3',x:'99'}).text,'6*x');
assert.equal(cas.evaluate(n,'integrate(gain*x,x,0,1)',true,{gain:'3',x:'99'}).text,'3/2');
assert.equal(cas.evaluate(n,'diff(gain*x,x)+x',true,{gain:'2',x:'4'}).text,'6');
assert.equal(cas.evaluate(n,'2e3+gain',true,{gain:'2',e:'99'}).text,'2002');
assert.throws(()=>cas.evaluate(n,'gain+1',true,{gain:'3*m'}),/not a scalar/);
console.log('Shared CAS variable checks passed');
assert.equal(cas.evaluate(n,'α_1*x+β',true,{'α_1':'2','β':'3'}).text,'3+2*x');
assert.equal(cas.evaluate(n,'solve(2*θ=6,θ)',true,{'θ':'99'}).text,'{3}');
assert.equal(cas.evaluate(n,'α₁+1',true,{'α_1':'2'}).text,'3');
console.log('Greek and subscript CAS checks passed');

// Physical Duo audit: incomplete keypad entries must not leak JavaScript errors.
for(const input of ['5+', '1/', 'x^', 'solve(2*x=,x)', 'matrix([1,],[2,3])']) {
 assert.throws(()=>evaluate(input), /Incomplete expression/, input);
}
equal('5+2','7');
equal('2^-3','1/8');
console.log('Incomplete expression guidance and recovery checks passed');

// A valid root extremely near a pole must not disappear during numeric checks.
for(const [equation,root] of [
 ['1e9=(10/26)/(x+0.15)','-389999999/2600000000'],
 ['1e12=(10/26)/(x+0.15)','-389999999999/2600000000000'],
 ['-1e9=(10/26)/(x+0.15)','-390000001/2600000000']
]) {
 equal('solve('+equation+',x)','{'+root+'}');
 const [left,right]=equation.split('=');
 assert.ok(n.subst(n('('+left+')-('+right+')'),'x',n(root)).isZero(),equation);
 assert.notEqual(evaluate('solve('+equation+',x)',false).text,'{}');
}
equal('solve(1/(x+0.15)=0,x)','{}');
equal('solve((x^2-1)/(x-1)=2,x)','{}');
assert.equal(cas.evaluate(n,'solve(gain=(10/26)/(x+0.15),x)',true,{gain:'1000000000',x:'99'}).text,'{-389999999/2600000000}');
console.log('Near-pole rational equation checks passed');
