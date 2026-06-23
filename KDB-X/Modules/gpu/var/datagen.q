
/ TUNE THESE PARAMETERS AS NEEDED
/ Total number of rows generated for the weighted PnL is nScenarions*nPositionsPerDay*nDays
/ The default parameters below generate approx 4.5gb of data and ~50mill rows of weighted PnL
/ ---

start:2025.01.01
nPositionsPerDay:30432
nScenarios:520
dbDir:`:db

/ ---

genData:{[nDays]
  if[`FAIL~@[system;"l pykx.q"; {`FAIL}];
   -2 "Failed to load pykx.q. Visit https://code.kx.com/pykx/3.1/pykx-under-q/intro.html to install.";
   exit 1
   ];

  if[`FAIL~@[.pykx.pyexec;"import numpy as np"; {`FAIL}];
   -2 "Failed to import numpy, ensure it is installed.";
   exit 1
   ];

  / make python rng available to q
  .pykx.pyexec"import numpy as np";
  .pykx.pyexec"EXPOSURE_SCALE = 100_000.0";
  .pykx.pyexec"EXPOSURE_SIGMA = 0.5";
  .pykx.pyexec"SCENARIO_VOL   = 0.02";

  genDay each start + til nDays
  }

/ Generate one days worth of weighted pnl data
/ @param d {date} Date to generate data for
genDay:{[d]
 -1 "Generating data for ",sd:string d;
 / initialize the random seed
 system"S ",sd except ".";

 `ownership set owners:genOwnership[d];
 `weight set weights:genWeights[d;owners];
 `pnl set genPnl[d;weights];
 `wsp set createWSPnlTab[d];

 saveToDisk[dbDir; d];
 };

genOwnership:{[d]
  ([]
    pvt:nPositionsPerDay#d+00:00:00;
    id1:nPositionsPerDay?6;
    id2:nPositionsPerDay?100000;
    id3:nPositionsPerDay?100000;
    id4:nPositionsPerDay?100;
    id5:nPositionsPerDay?150;
    id6:nPositionsPerDay?2500;
    ownership:nPositionsPerDay?1.0
  )
 }

genWeights:{[d;owners]
  t:owners;

  / Compute day index to offset IDs so they are globally unique over multiple days.
  dayIdx:d-start;
  baseId:dayIdx*nPositionsPerDay;
  / Unique IDs in [base_id, base_id + n), shuffled so they aren't correlated with row order.
  positionIds:baseId+neg[nPositionsPerDay]?nPositionsPerDay;
  t:update position_key_id:positionIds from t;
  t:update weight:nPositionsPerDay?1.0 from t;
  t
 };

genPnl:{[d;weights]
  / With unique IDs, unique_positions == n and equals the order in position_ids.
  uniquePositions:weights`position_key_id;

  posCol:raze nScenarios#/:uniquePositions;
  scenCol:raze nPositionsPerDay#enlist til nScenarios;

  / Signed P&L = exposure × return
  npos:count uniquePositions;
  nrows:npos*nScenarios;

  seed:string[d] except ".";
  .pykx.pyexec"rng = np.random.default_rng(",seed,")";
  .pykx.pyexec"npos = ",string npos;
  .pykx.pyexec"nrows = ",string nrows;
  exposures:.pykx.qeval"rng.lognormal(mean=np.log(EXPOSURE_SCALE), sigma=EXPOSURE_SIGMA, size=npos).astype(np.float32)";
  exposures:raze nScenarios#/:exposures;
  returns:.pykx.qeval"rng.normal(loc=0.0, scale=SCENARIO_VOL, size=nrows).astype(np.float32)";
  pnl:exposures*returns;

  t:([] pvt:count[pnl]#d+00:00:00);
  t:update position_key_id:posCol from t;
  t:update scenario_id:scenCol from t;
  update sim_pnl:pnl from t
 };

createWSPnlTab:{[d]
  join_keys:`id1`id2`id3`id4`id5`id6;
  weight_slice:select pvt,id1,id2,id3,id4,id5,id6,position_key_id,weight from weight;
  own_slice:select pvt,id1,id2,id3,id4,id5,id6,ownership from ownership;
  wo_join:weight_slice lj join_keys xkey own_slice;
  wo:select id1,id2,id3,id4,id5,id6,position_key_id,weighted_ownership:weight*ownership from wo_join;
  pnl_slice:select position_key_id,scenario_id,sim_pnl from pnl;
  t:pnl_slice lj `position_key_id xkey wo;
  t:select position_key_id,scenario_id,id1,id2,id3,id4,id5,id6,weighted_sim_pnl:sim_pnl*weighted_ownership from t;
  t:`scenario_id xasc t;
  t:update `p#scenario_id from t;
  t
  };

/ Directory path and date partition to save all tables in
saveToDisk:{[dir;d]
  .Q.dpt[dir;d;`ownership];
  .Q.dpft[dir;d;`position_key_id;`weight];
  .Q.dpft[dir;d;`position_key_id;`pnl];
  .Q.dpft[dir;d;`scenario_id;`wsp];
  }

