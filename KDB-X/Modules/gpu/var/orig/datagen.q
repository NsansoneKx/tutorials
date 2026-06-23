\l /mnt/nvme2/demodb/risk/db

/ Table Schemas
ownership:([]pvt:`timestamp$();id1:`int$();id2:`int$();id3:`int$();id4:`int$();id5:`int$();id6:`int$();ownership:`float$());
pnl:([]pvt:`timestamp$();position_key_id:`int$();scenario_id:`int$();sim_pnl:`float$());
weight:([]pvt:`timestamp$();id1:`int$();id2:`int$();id3:`int$();id4:`int$();id5:`int$();id6:`int$();position_key_id:`int$();weight:`float$());

/ Data Types
ot:" ",upper exec t from (meta ownership);
pt:" ",upper exec t from (meta pnl);
wt:" ",upper exec t from (meta weight);

/ Define the directory 
dir:`:/mnt/nvme2/demodb/risk/data;

/ List of filenames
list:key dir;

/ Loading data into kdb
loadData:{
    / getting the file name
    file:x;

    / figuring out the date from the filename
    dsi:ss[string file;"????-??-??"]0;
    dt:"D"$(string file)[dsi+til 10];

    / creating the path
    path:1_string ` sv dir,file;
    system  "gunzip ",path;
    path:(".gz" vs path) 0;

    / deciding which table name and type
    $[file like "ownership*";(types:ot;name:`ownership);file like "sim*";(types:pt;name:`pnl);(types:wt;name:`weight)];

    / reading the into the table from csv
    t:(types;enlist csv) 0: hsym `$path;
    $[file like "weight*";t:`position_key_id xasc t;file like "sim*";t:`position_key_id xasc t;t];

    / gzip the file on disk
    system  "gzip ",path;

    / writing to disk
    dbDir:` sv (`$-1_"/" vs string dir),`db;
    (.Q.dd[dbDir]`$string dt,name,`) set .Q.en[dbDir;t];

    / clearing table from mem
    t:(::);
    .Q.gc[];
    }

createWSPnlTab:{[d]
    join_keys:`id1`id2`id3`id4`id5`id6;
    weight_slice:select date,pvt,id1,id2,id3,id4,id5,id6,position_key_id,weight from weight where date=d;
    own_slice:select date,pvt,id1,id2,id3,id4,id5,id6,ownership from ownership where date=d;
    wo_join:weight_slice lj join_keys xkey own_slice;
    wo:select id1,id2,id3,id4,id5,id6,position_key_id,weighted_ownership:weight*ownership from wo_join;
    pnl_slice:select position_key_id,scenario_id,sim_pnl from pnl where date=d;
    t:pnl_slice lj `position_key_id xkey wo;
    t:select position_key_id, scenario_id, id1, id2, id3, id4, id5, id6, weighted_sim_pnl:sim_pnl*weighted_ownership from t;
    t:`scenario_id xasc t;
    t:update `p#scenario_id from t;
    dir:`:/mnt/nvme2/demodb/risk/db;
    .Q.gc[];
    (.Q.dd[dir]`$string d,`wsp,`) set .Q.en[dir;t];
    .Q.gc[];
    };
