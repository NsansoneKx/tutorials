

.gpu:use`kx.gpu

\l var.q

PWD:first system"pwd";

/ Change database to data location
\l db

/ expects 3 dates in the datebase
L:{(x;`$":",PWD,"/db/2025.01.0",string[x],"/wsp/")} each 1 + til 3

D:{.gpu.setDev x[0]; (x[0];.gpu.to select from x[1])} peach L

latencies:([]mode:();level:();risk:();startDate:();endDate:();queryLatency:())

.d:2025.01.01 + til 3

fgpu2:{[level;risk;startDate;endDate]
    t:.z.p;
    r:calcVarGPU[;`scenario_id`id1;level] peach D c:where .d within (startDate;endDate);
    riskGroup:{first each key x} each r;
    VAR:value each r;
    res:select date,VAR,queryLatency:.z.p-t from (ungroup ([]date:.d c;riskGroup;VAR)) where date within (startDate;endDate),riskGroup = risk;`latencies upsert (`GPU;level;risk;startDate;endDate;.z.p-t);
    res
    }

fcpu2:{[level;risk;startDate;endDate]
    t:.z.p;
    r:calcVar[;`scenario_id`id1;level] peach d:.d where .d within (startDate;endDate);
    res:select date,VAR,queryLatency:.z.p-t from ungroup ([]date:d;riskGroup:{x`id1}each r;VAR:{x`VaR}each r) where date within (startDate;endDate),riskGroup = risk;`latencies upsert (`CPU;level;risk;startDate;endDate;.z.p-t);
    res
    }

