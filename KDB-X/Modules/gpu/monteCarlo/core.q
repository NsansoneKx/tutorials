/ core.q -- FMMC primitives: RNG, linear algebra, tail statistics, CLI parsing.
/ No state, no I/O. Load via q/fmmc.q, not directly.
/ --
/ Portions adapted from funq and qtips, (c) Nick Psaris, MIT licence:
/   https://github.com/psaris/funq    https://github.com/psaris/qtips
/ Specifically: norminv (.stat.norminv, Beasley-Springer-Moro), erf/ncdf
/ (.stat.erf/.stat.cnorm), horner (.stat.horner), pctile (.stat.pctile) and
/ mcstat (.deriv.mcstat).

\d .fmmc

/ The only error idiom in this package. Signals `msg when cond is false.
assert:{[c;m] if[not c;'`$m]; 1b}

/ ------------------------------------------------------------------ RNG

/ Box-Muller, using BOTH the sin and cos halves, so one uniform per normal.
/ Measured 29.8 ms/1e6 -- 1.6x faster than the inverse-CDF norminv below and
/ 1.24x faster than a cos-only Box-Muller, despite needing twice the uniforms,
/ and its tail is accurate where VaR needs it to be (1e6 draws: q99 2.3311 vs
/ true 2.32635, tail mean 2.6597 vs 2.6652).
/ Odd x recurses on x+1 and drops one draw.
/ The radius uses 1-u so u1 is in (0,1]: q's k?1f has 32-bit resolution and returns an exact 0
/ about once per 4.3e9 draws, and log 0 = -0w turns that draw into an infinite gross downstream.
nrm:{$[x=2*k:x div 2; raze sqrt[-2*log 1f-k?1f]*/:(sin;cos)@\:(2*acos[-1])*k?1f; -1_.z.s 1+x]}

/ x uniforms on [0,1). Single point of contact with q's RNG.
unif:{x?1f}

/ ------------------------------------------------------- linear algebra

/ n x n identity. Note the (n,n)# form: a bare `n n#` with a variable n is an
/ indexing expression and signals 'domain.
eye:{(x,x)#1.0,x#0.0}

/ Cholesky-Banachiewicz. Returns lower-triangular L with A = L mmu flip L.
/ Measured max err 2.2e-16 at K=20, <1 ms.
/ The PD assert is ours -- without it a non-positive-definite A yields sqrt of a
/ negative, i.e. 0n silently propagating into every downstream array (funq's
/ .ml.mchol has this failure mode).
chol:{[A]
  n:count A; L:(n,n)#0.0; i:0;
  while[i<n; j:0;
    while[j<i; L[i;j]:(A[i;j]-sum L[i;til j]*L[j;til j])%L[j;j]; j+:1];
    L[i;i]:sqrt A[i;i]-sum t*t:L[i;til i]; i+:1];
  assert[not any null raze L; "chol: input is not positive definite (nulls in L)"];
  assert[all 0<L ./: 2#/:til n; "chol: input is not positive definite (non-positive diagonal)"];
  L}

/ Round x to the nearest fp32 value but keep it fp64-TYPED. mmu signals a bare
/ 'length on real (fp32) operands, so fp32 can only ever be a value constraint
/ here, never a storage type. Recurses into matrices and lists of vectors.
f32:{$[0h=type x; .z.s each x; "f"$"e"$x]}

/ ------------------------------------------- normal distribution (vendored)

/ Horner's method. x:coefficients, y:data.
horner:{{z+y*x}[y]/[x]}

/ Beasley-Springer-Moro inverse normal CDF, central and tail regions.
cnorminv:{
  a:-25.44106049637 41.39119773534 -18.61500062529 2.50662823884;
  b: 3.13082909833 -21.06224101826 23.08336743743 -8.47351093090 1;
  x*:horner[a;s]%horner[b] s:x*x-:.5;
  x}
tnorminv:{
  a:0.0000003960315187 0.0000002888167364 0.0000321767881768
    0.0003951896511919 0.0038405729373609 0.0276438810333863
    0.1607979714918209 0.9761690190917186 0.3374754822726147;
  horner[a] log neg log 1f-x}
/ Inverse normal CDF, vectorised over x. Used only for the closed-form
/ validation gates -- never in the hot path (measured 1.6x slower than nrm).
norminv:{
  i:x<.5;
  x:?[i;1f-x;x];
  x:?[x<.92;cnorminv x;tnorminv x];
  ?[i;neg x;x]}

/ Abramowitz & Stegun 7.1.26 error function, ~1e-7 absolute. That is ample for
/ the 1% CVaR gate but IS the limiting term if anyone tightens it below ~1e-5;
/ swap in a Hart/West rational if so. G0's ncdf-of-norminv identity is what
/ tells you which one you have.
erf:{
  a: 1.061405429 -1.453152027 1.421413741 -0.284496736 0.254829592;
  t:1f%1f+0.3275911*abs x;
  t:1f-t*horner[a;t]*exp neg x*x;
  t*1 -1f x<0f}
/ Standard normal CDF, vectorised.
ncdf:{.5*1f+erf x%sqrt 2f}

/ Exact z-quantiles, to anchor the norminv gate. Full fp64 precision.
zq:0.95 0.99 0.999!1.6448536269514722 2.3263478740408408 3.090232306167813

/ ------------------------------------------------------------ statistics

/ Percentile, vectorised over p -- so one sort prices every confidence level.
pctile:{[p;x] x iasc[x] -1+ceiling p*count x}

/ Monte-Carlo summary: expected value, 95% standard error, sample count.
mcstat:{`ev`err`n!(avg x;1.96*sdev[x]%sqrt n;n:count x)}

/ First four moments, for the RNG distribution gate.
/ Explicit [v] signature on purpose: a lambda with no signature takes its arity
/ from whichever of x/y/z appear ANYWHERE in the body, assignments included, so
/ a local named y would silently make this a 2-arg function (it returns a
/ projection rather than signalling, which is the nasty part).
moments:{[v]
  m:avg v; d:sdev v; c:v-m;
  `n`mean`dev`skew`kurt!(count v;m;d;(avg c xexp 3)%d xexp 3;(avg c xexp 4)%d xexp 4)}

/ Non-parametric confidence interval on the c-quantile of an ASCENDING-sorted
/ sample, from the binomial order-statistic sd sqrt(M*c*(1-c)). This is the one
/ statistical yardstick every Monte-Carlo gate uses -- no density estimate, no
/ bootstrap. z is in standard deviations (3 => ~99.7%).
varCi:{[s;c;z]
  M:count s; i:M-ceiling (1-c)*M;
  d:`long$0.5+z*sqrt M*c*1f-c;
  (s 0|i-d; s (M-1)&i+d)}

/ Step 6. Sorts Loss ONCE ascending, then reads every confidence level off that
/ one sort. Indexing is identical to fmmc.py:172-176: worst losses are the
/ largest values, k=ceiling((1-c)*M), VaR is the k-th worst, CVaR their mean.
tail:{[loss;cs]
  M:count loss; s:asc loss;
  f:{[s;M;c]
    assert[(c>0f)&c<1f; "conf must be in (0,1)"];
    k:ceiling (1-c)*M;
    assert[k>=1; "conf too high for M: k<1"];
    if[k<100; -1 "  warn: only ",string[k]," tail scenarios at c=",string[c],
                  " -- CVaR is noisy (FMMC_method.md tail resolution)"];
    ci:varCi[s;c;3];
    `c`k`var`cvar`varLo`varHi!(c;k;s M-k;avg s[(M-k)+til k];ci 0;ci 1)};
  ds:f[s;M] each (),cs;
  flip (key first ds)!flip value each ds}

/ ------------------------------------------ closed-form one-hot portfolio
/ With w one-hot on asset i the portfolio collapses to a single lognormal:
/ Loss = 1-exp(X), X ~ N(m;v) exactly, so VaR and CVaR have closed forms and
/ the whole pipeline can be validated with no reference implementation.
\d .fmmc.cf
/ m:mu_p[i], v:total horizon variance of asset i, c:confidence.
/ Named VaR/CVaR not var/cvar -- `var` is a reserved q keyword and signals 'assign.
VaR:{[m;v;c] 1f-exp m-(.fmmc.norminv c)*sqrt v}
/ From E[e^X 1{X<=a}] = exp(m+v/2)*Phi((a-m-v)/sqrt v), a the (1-c) quantile.
CVaR:{[m;v;c] 1f-(exp m+v%2)*(.fmmc.ncdf neg[.fmmc.norminv c]-sqrt v)%1f-c}
/ Total horizon variance of asset i: systematic + idiosyncratic.
v0:{[pre;i] (sum x*x:pre[`BLt][;i])+p*p:pre[`sigma_p] i}
\d .fmmc

/ ------------------------------------------------------------------ CLI

/ Parse .z.x against a defaults dict, coercing each value to the TYPE of its
/ default and rejecting unknown keys (typo protection).
/ Long single-dash names only: -M, -N and -K are reserved q options and signal
/ 'M invalid, while -s, -w, -T and -e are silently swallowed by q itself.
opts:{[spec;argv]
  o:.Q.opt argv;
  bad:key[o] except key spec;
  assert[0=count bad; "unknown flag(s): ",", " sv string bad];
  cast:{[d;v]
    $[-1h=t:type d; 1b;                            / bare flag => true
      -11h=t; `$first v;
      -9h=t;  "F"$first v;
      -7h=t;  "J"$first v;
      9h=t;   "F"$"," vs first v;
      7h=t;   "J"$"," vs first v;
      first v]};                                    / strings pass through
  spec,(key o)!cast'[spec key o;value o]}

\d .
