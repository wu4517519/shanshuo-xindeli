%%%-------------------------------------------------------------------
%%% @author yzq <yanziqiao@qiqugames.com>
%%% @copyright (C) 2018, yzq
%%% @doc
%%%   金币仙市配置
%%% @end
%%% Created : 1 June 2018 by yzq
%%%-------------------------------------------------------------------
-module(market_gold_data).

-include("common.hrl").
-include("data_config.hrl").

-export([
         cfg/0
         , get/1
        ]).

-define(item_fields, [id, base_id, catalg, init_price, init_stock, open_lev, max_price, min_price, limit_type, limit_num]).
-define(all_tables, ["技能", "阵法", "突破", "高级技能", "其他"]).

cfg() ->
    #data_cfg{
       name = market_gold_data
       , lua_name = market_gold_data
       , inc = ["market_gold.hrl"]
       , desc = "金币仙市数据"
       , source = "market_gold_data.xml"
       , target = "market_gold_data.erl"
       , callback = [
                     {{get,undefined}, cb_fun, handle, {get_record, ?all_tables, base_id, market_gold_item_data, ?item_fields}}
                     , {get_all_items, cb_fun, handle, {record_list, ?all_tables, market_gold_item_data, ?item_fields}}
                     , {get_catalg_items, cb_fun, handle, {tuple_type, ?all_tables, catalg, [base_id, open_lev]}}
                     , {get_const, cb_fun, handle, {get_fun, ["常量配置"], "get_const(~s) -> ~s; %% ~ts", [key,val,desc]}}
                    , {{get_invisible_price,undefined}, cb_fun, handle, {get_tuple, ["隐藏商品"], id, price}}
                    , {{get_const_price,undefined}, cb_fun, handle, {get_tuple, ["固定出售"], id, discount}}
                    , {{get_invisible_open_lev,undefined}, cb_fun, handle, {get_tuple, ["隐藏商品"], id, open_lev}}
                    , {{get_const_open_lev,undefined}, cb_fun, handle, {get_tuple, ["固定出售"], id, open_lev}}
                    , {{get_exchange_item,undefined}, cb_fun, handle, {get_tuple, ["转换出售"], id, [exchange_id, exchange_num]}}
                    , {{get_exchange_open_lev,undefined}, cb_fun, handle, {get_tuple, ["转换出售"], id, open_lev}}
                    ]
       , callback_cli = [
              {market_gold_cost, cb_fun_lua, handle, {key_val, [ "常量配置"], [key], all}}
              ,{skill_shop_list, cb_fun_lua, handle, {key_val, ["技能"], [id], all}}
              ,{form_shop_list, cb_fun_lua, handle, {key_val, ["高级技能"], [id], all}}
              ,{break_shop_list, cb_fun_lua, handle, {key_val, ["突破"], [id], all}}
              ,{other_shop_list, cb_fun_lua, handle, {key_val, ["其他"], [id], all}}
              ,{hide_sell_list, cb_fun_lua, handle, {key_val, ["隐藏商品"], [id], all}}
              ,{stable_sell_list, cb_fun_lua, handle, {key_val, ["固定出售"], [id], all}}
              ,{change_sell_list, cb_fun_lua, handle, {key_val, ["转换出售"], [id], all}}
              ,{explain, cb_fun_lua, handle, {key_val, ["玩法说明"], [id], all}}
       ]
       , sheet =
           [
             {["常量配置"], [
               #f_column{type = atom, name = key, desc = "标签", primary = true, mod = all}
               ,#f_column{type = term, name = val, desc = "值", add_list_sign=false,val_cli="0", mod = all}
               ,#f_column{type = bstr, name = desc, desc = "描述", mod = all}
            ]}
            , {?all_tables
               , [
                  #f_column{desc = "物品编号", type = int, name = id}
                  , #f_column{desc = "物品ID", type = int, name = base_id, mod = all}
                  , #f_column{desc = "名称", type = bstr, name = name}
                  , #f_column{desc = "类型", type = kv, kv_type = {?MODULE, get, [catalg]}, name = catalg, mod = all}
                  , #f_column{desc = "初始价格", type = int, name = init_price, mod = all}
                  , #f_column{desc = "初始库存", type = int, name = init_stock, mod = all}
                  , #f_column{desc = "价格上限", type = int, name = max_price, mod = all}
                  , #f_column{desc = "价格下限", type = int, name = min_price, mod = all}
                  , #f_column{desc = "开放等级", type = int, name = open_lev, mod = all}
                  , #f_column{desc = "限购类型", type = kv, kv_type = {?MODULE, get, [limit_type]}, val = 0, name = limit_type, mod = all}
                  , #f_column{desc = "限购数量", type = int, name = limit_num, mod = all}
                  , #f_column{desc = "排序优先级", type = int, name = sort, mod = all}
              ]}
             , {["隐藏商品"]
             , [
                 #f_column{desc = "道具Id", type = int, name = id}
                 , #f_column{desc = "道具名称", type = bstr, name = name, mod = all}
                 , #f_column{desc = "出售单价", type = int, name = price,mod = all}
                 , #f_column{desc = "限制等级", type = int, name = open_lev,mod = all}
             ]}
             , {["固定出售"]
             , [
                 #f_column{desc = "道具Id", type = int, name = id}
                 , #f_column{desc = "道具名称", type = bstr, name = name, mod = all}
                 , #f_column{desc = "出售折扣", type = int, name = discount, comment = "千位数",mod = all}
                 , #f_column{desc = "限制等级", type = int, name = open_lev,mod = all}
             ]}
             , {["转换出售"]
             , [
                 #f_column{desc = "道具Id", type = int, name = id, mod = all}
                 , #f_column{desc = "道具名称", type = bstr, name = name, mod = client}
                 , #f_column{desc = "转换道具ID", type = int, name = exchange_id, mod = all}
                 , #f_column{desc = "转换道具数量", type = int, name = exchange_num}
                 , #f_column{desc = "限制等级", type = int, name = open_lev}
             ]}
             ,{["玩法说明"], [
                  #f_column{type = int, name = id, desc = "标签", primary = true, mod = client}
                  ,#f_column{type = str, name = title, desc = "标签名", mod = client}
                  ,#f_column{type = str, name = desc, desc = "内容", mod = client}
            ]}
           ]
      }.

get(catalg) ->
    [{"技能", 1}
     , {"阵法", 5}
     , {"突破", 3}
     , {"其他", 4}
     , {"高级技能", 2}
    ];
get(limit_type) ->
    [{"无", 0}
     , {"日限购", 1}
     , {"周限购", 2}
    ];
get(_) ->
    [].
