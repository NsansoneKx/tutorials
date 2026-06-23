compute_var:{[dist;qtl] if[0=count dist; :0nf]; sdist:asc dist; sdist floor qtl*count sdist};

calcVar:{[d;aggs;varVal]
      aggs:$[11h=type aggs;aggs;enlist aggs];
      aggs:distinct aggs,`scenario_id;
      pos_aggs:aggs except `scenario_id;
      qtl:1-varVal%100;
    //Creating t based on inputted aggs
      t:$[0=count pos_aggs;
          select scenario_id,weighted_sim_pnl from wsp0 where date=d;
          ?[(select from wsp where date=d);();0b;(pos_aggs,`scenario_id`weighted_sim_pnl)!(pos_aggs,`scenario_id`weighted_sim_pnl)]];
      // Group by pos_aggs and scenario_id, sum weighted PnL
       group_cols:(enlist `scenario_id),pos_aggs;
         batches:10 cut distinct exec scenario_id from t;
        partial:{[t;gc;si]?[select from t where scenario_id in si;();gc!gc;(enlist `ws)!enlist (sum;`weighted_sim_pnl)]}[t;group_cols;] peach batches;
        pos_groups:?[raze partial;();group_cols!group_cols;(enlist `ws)!enlist (sum;`ws)];        
        // Calculate the VaR
         pos_groups:$[0=count pos_aggs;
                  compute_var[exec ws from pos_groups; qtl];
                  [grouped_ws:exec ws from ?[pos_groups;();(pos_aggs)!pos_aggs;enlist[`ws]!enlist `ws];?[pos_groups;();1b;pos_aggs!pos_aggs]^([]VaR:compute_var[;qtl] peach grouped_ws)]];
         pos_groups
             }


calcVarGPU:{[xx;aggs;varVal]
          .gpu.setDev xx[0];
          t:xx[1];
          aggs:$[11h=type aggs;aggs;enlist aggs];
          aggs:distinct aggs,`scenario_id;
          pos_aggs:aggs except `scenario_id;
          qtl:1-varVal%100;
          group_cols:pos_aggs,(enlist `scenario_id);
          sorted:.gpu.xasc[pos_aggs,`x] .gpu.select[.gpu.select[t;();group_cols!group_cols;(pos_aggs, `x)!({(max;x)} each pos_aggs),enlist (sum;`weighted_sim_pnl)];();0b;(pos_aggs,`x)!pos_aggs,`x];
          v:.gpu.from sorted;
          $[count pos_aggs;
               [m:select r:qt+sums 0^prev x from a:?[v;();pos_aggs!pos_aggs;(`qt`x)!((floor;(*;qtl;(count;`x)));(count; `x))]; 
                  :(flip (0!a) pos_aggs)!v[`x] m`r];
                (v`x) @floor qtl * count v] 
    };
