/ Shared notebook/dashboard analytics. Load after defining trade and quote.
/ See README.md for schemas, API contracts, and the markout convention.
.tca.columns:`$("t",/:string til 50);
.tca.offsets:0D00:00:00.010*til 50;
.tca.gpuEnabled:0b;
latencies:([]mode:`symbol$();symbol:`symbol$();queryLatency:`timespan$());

/ Prepare quotes once; call again after replacing data or changing date.
.tca.prepare:{[d;gpuEnabled]
 if[not -14h=type d;'"date must be a date atom"];
 if[null d;'"date must not be null"];
 if[not -1h=type gpuEnabled;'"gpuEnabled must be a boolean atom"];
 .tca.gpuEnabled:0b;
 .tca.day:d;
 q::`sym`time xasc select time:date+time,sym,mid:(bid+ask)%2 from quote where date=d;
 q::update `g#sym from q;
 if[gpuEnabled;
  .gpu:use`kx.gpu;
  Q::.gpu.xto[`time`sym] q;
  .gpu.sync[]];
 .tca.gpuEnabled:gpuEnabled;
 latencies::0#latencies;
 ::
 };

/ Only the two join keys move per horizon; quote keys stay resident.
.tca.midAt:{[t;mode;offset]
 probe:select time:time+offset,sym from t;
 $[(mode=`GPU)&0<count q;
   exec mid from .gpu.from .gpu.aj[`sym`time;.gpu.xto[`time`sym] probe;Q];
   exec mid from aj[`sym`time;probe;q]]
 };

.tca.run:{[sy;mode]
 if[not mode in `CPU`GPU;'"mode must be CPU or GPU"];
 if[(mode=`GPU)&not .tca.gpuEnabled;'"GPU not enabled: call .tca.prepare[date;1b]"];
 started:.z.p;
 t:select from trade where date=.tca.day,sym=sy;
 if[any (null t`price)|((t`price)<=0)|(t`price)=0w;'"trade prices must be positive and finite"];
 t:update time:date+time from t;
 mids:.tca.midAt[t;mode;] each .tca.offsets;
 returns:(mids-\:t`price)%\:t`price;
 direction:signum first returns;
 result:flip (flip t),.tca.columns!(returns*\:direction);
 `latencies upsert (mode;sy;.z.p-started);
 result
 };

fcpu:{[sy].tca.run[sy;`CPU]};
fgpu:{[sy].tca.run[sy;`GPU]};
calcLatency:{[s;p]
 started:.z.p;
 result:.tca.run[s;p];
 update date:`date$time,hour:time.hh,queryLatency:.z.p-started from result
 };
