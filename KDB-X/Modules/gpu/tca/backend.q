.gpu:use`kx.gpu

/ Contains trade and quote tables
\l db

q:select time:date+time,`g#sym,mid:(bid+ask)%2 from quote where date=last date;
Q:.gpu.xto[`time`sym] q;

latencies:([]mode:();symbol:();queryLatency:());

fgpu:{[sy]
 ts:.z.p;
 tt:select from trade where date=last[date],sym=sy;
 tt:update time:date+time from tt;
 T:.gpu.xto[`time`sym] tt;

 G:delete mid from {x:![.gpu.from .gpu.aj[`sym`time;x;Q];();0b;appendMid[y]];update time:time + 10000000 from x}/[T;til 50];
 P:{![x;();0b;enlist[a]!enlist (%;(-;(a:`$"t",string y);`price);`price)]}/[G;til 50];
 res:{![x;();0b;enlist[a]!enlist ((*;(signum;`t0);a:`$"t",string y))]}/[P;til 50];
 `latencies upsert (`GPU;sy;.z.p-ts); 
 update time:time-0D00:00:00.50000000 from .gpu.from res
 };

fcpu:{[sy]
 ts:.z.p;
 t:select from trade where date=last[date],sym=sy;
 t:update time:date+time from t;
 C:delete mid from {c:$[y=0;y;10000000];![aj[`sym`time;update  time:time + c from x;q];();0b;appendMid[y]]}/[t;til 50];
 P:{![x;();0b;enlist[a]!enlist (%;(-;(a:`$"t",string y);`price);`price)]}/[C;til 50];
 res:{![x;();0b;enlist[a]!enlist ((*;(signum;`t0);a:`$"t",string y))]}/[P;til 50];
 `latencies upsert (`CPU;sy;.z.p-ts); 
 update time:time-0D00:00:00.49000000 from res
 };

/ append the mid col at a given tX
appendMid:{((),`$("t",string[x]))!((),`mid)};

calcLatency:{[s;p] 
 t:.z.p;
 update queryLatency:.z.p-t from $[p=`GPU;
    update date:`date$time, hour:time.hh from fgpu s; 
    update date:`date$time, hour:time.hh from fcpu s]
 }
