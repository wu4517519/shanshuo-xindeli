%%%-------------------------------------------------------------------
%%% @author liwl <liwl@syg.com>
%%% @copyright (C) 2015, liwl
%%% @doc
%%%   银币市场配置
%%% @end
%%% Created : 4 June 2015 by liwl <liwl@syg.com>
%%%-------------------------------------------------------------------
-module(market_silver_data).

-include("data_config.hrl").

-export([
         cfg/0
         , get/1
        ]).

-define(type_tabs, ["古董"]).
%% -define(item_fields, [base_id, type, classes, min_lev, max_lev, is_quest_need, def_price, is_system, step, min_price, max_price]).

cfg() ->
    #data_cfg{
       name = market_silver_data
       , lua_name = market_silver_data
       , inc = ["market_silver.hrl", "gain.hrl"]
       , desc = "银币市场数据"
       , source = "market_silver_data.xml"
       , target = "market_silver_data.erl"
       , callback = [{get_item_by_type, cb_fun, handle, {record_type, ?type_tabs, type, market_silver_item_data, all}}
                     , {{get,undefined}, cb_fun, handle, {get_record, ?type_tabs, base_id, market_silver_item_data, all}}
                     , {get_all_items, cb_fun, handle, {record_list, ?type_tabs, market_silver_item_data, all}}
                     , {{get_cell_loss, "[]"}, cb_fun, handle, {get_tuple, ["摊位开放"], id, loss}}
                     , {{get_recover_upprice,{124,105}}, cb_fun, handle, {get_tuple, ["回购与价格涨幅"], base_id, all }}
                     , {get_const, cb_fun, handle, {get_fun, ["常量配置"], "get_const(~s) -> ~s; %% ~ts", [key,val,desc]}}
                    ]
       , callback_cli = [
                            {market_sliver_cost, cb_fun_lua, handle, {key_val, [ "常量配置"], [key], all}}
                            ,{antique_list, cb_fun_lua, handle, {key_val, [ "古董"], [base_id], all}}
                            ,{shop_open, cb_fun_lua, handle, {key_val, ["摊位开放"], [id], all}}
                        ]
       , sheet =
           [
             {["常量配置"], [
               #f_column{type = atom, name = key, desc = "标签", primary = true, mod = all}
               ,#f_column{type = term, name = val, desc = "值", add_list_sign=false,val_cli="0", mod = all}
               ,#f_column{type = bstr, name = desc, desc = "描述", mod = all}
             ]}
             ,{["古董"]
             , [
                #f_column{desc = "物品基础Id", type = int, name = base_id, mod = all}
                , #f_column{desc = "名称", type = bstr, name = name, mod = desc}
                , #f_column{desc = "商品类型", type = kv, kv_type = {?MODULE, get, [type]}, name = type, mod = all}
                , #f_column{desc = "组", type = int, name = group}
                , #f_column{desc = "组序号", type = int, name = group_id}
                , #f_column{desc = "系统生成", type = kv, kv_type = bool, name = is_system}
                , #f_column{desc = "开放等级", type = int, name = open_lev}
                , #f_column{desc = "任务道具", type = kv, kv_type = bool, name = is_quest_need, mod = all}
                , #f_column{desc = "货币类型", type = kv, kv_type = {kv, get, [gain_label, ["银币", "钻石"]]}, name = gain_label, mod = all}
                , #f_column{desc = "默认价格", type = int, comment = "整数", name = def_price, mod = all}
                , #f_column{desc = "价格下界", type = int, comment = "整数", name = min_price, mod = all}
                , #f_column{desc = "价格上界", type = int, comment = "整数", name = max_price, mod = all}
                , #f_column{desc = "前置价格物品", type = int, comment = "整数", name = pre_base_id}
                , #f_column{desc = "价格联动类型", type = kv, kv_type = {?MODULE, get, [chain_type]}, name = chain_type, comment = "默认为“不低于前置”", width = 100}
                , #f_column{desc = "前置价格百分比", type = int, comment = "整数，千位数", name = pre_pcnt}
                , #f_column{desc = "更新日期", type = term, comment = "{年, 月, 日}", name = update_time, add_list_sign = false}
                , #f_column{desc = "系统生成权重", type = int, comment = "整数，千位数", name = make_pcnt}
                , #f_column{desc = "随机出现数量", type = term, comment = "{最小，最大}", name = rand_num, add_list_sign = false}
               ]
            }
            , {["摊位开放"]
               , [#f_column{desc = "编号", type = int, name = id}
                  , #f_column{type = term, name = loss, desc = "开放消耗", mod = all}
                 ]
              }
            , {["回购与价格涨幅"]
               , [
                  #f_column{desc = "物品基础Id", type = int, name = base_id, mod = desc}
                  ,#f_column{desc = "道具名", type = bstr, name = name, mod = desc}
                  ,#f_column{desc = "回购价格比", type = int, name = recover_precent, mod = all}
                  ,#f_column{desc = "上调价格比", type = int, name = upprice_precent, mod = all}
                 ]
              }
           ]
      }.

get(type) ->
    [{"古董", 1}
    ];
get(chain_type) ->
    [{"不低于前置", 0}
     , {"前置固定倍数", 1}
    ];
get(_) ->
    [].
