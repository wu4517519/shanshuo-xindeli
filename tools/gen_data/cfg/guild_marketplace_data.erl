%%----------------------------------------------------
%% 数据配置文件
%% @author xxxx@xxx.xxx
%%----------------------------------------------------
-module(guild_marketplace_data).
-export([cfg/0
        ,get/1]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = guild_marketplace_data
        ,lua_name = guild_marketplace_data
        ,js_name = guild_marketplace_data
        ,desc = "配置数据"
        ,source = "guild_marketplace_data.xml"
        ,target = "guild_marketplace_data.erl"
        ,splitv = 1
        ,head_rows = 1
        ,inc = []
        ,callback = [
            {{get_const, undefined}, cb_fun, handle, {get_fun, ["常量配置"], "get_const(~ts) -> ~ts; %% ~ts", [key, val, desc]}}
            ,{{get_can_sell, undefined}, cb_fun, handle, {get_tuple, ["物品信息"], id, is_sell}}
            ,{{get_max_num, undefined}, cb_fun, handle, {get_tuple, ["物品信息"], id, [is_pile, max_pile, capacity]}}
            ,{{get_end_day, undefined}, cb_fun, handle, {get_tuple, ["物品信息"], id, end_time}}
            ,{{get_sell_price, undefined}, cb_fun, handle, {get_tuple, ["物品信息"], id, sell}}
            ,{{get_buy_price, undefined}, cb_fun, handle, {get_tuple, ["物品信息"], id, price}}
            ,{{get_is_board, undefined}, cb_fun, handle, {get_tuple, ["物品信息"], id, is_board}}
            ,{{get_buy_radio, undefined}, cb_fun, handle, {get_tuple, ["物品信息"], id, radio}}
            ,{{get_day_buy, undefined}, cb_fun, handle, {get_tuple, ["物品信息"], id, day_buy}}
        ]
        ,callback_cli = [
             {const, cb_fun_lua, handle, {key_val, ["常量配置"], key, [val, desc]}}
            ,{item_info, cb_fun_lua, handle, {val_str, [ "物品信息"], [id], all}}
            ,{dic_item_info, cb_fun_lua, handle, {key_val, [ "物品信息"], [id], is_sell}}
            ,{explain, cb_fun_lua, handle, {key_val, ["玩法说明"], [id], all}}
            ,{landlady_info, cb_fun_lua, handle, {list_val, [ "看板娘设置"], [action_id], all}}
        ]
        ,sheet = [
            {["常量配置"], [
                    #f_column{type = atom, name = key, desc = "键", primary = true, mod = all}
                    ,#f_column{type = term, name = val, desc = "值", add_list_sign=false, mod = all}
                    ,#f_column{type = str, name = desc, desc = "描述", mod = all}
                ]}
            ,{["物品信息"], [
                    #f_column{type = int, name = id, desc = "基础ID", mod = all}
                    ,#f_column{type = str, name = name, desc = "物品名称", mod = all}
                    ,#f_column{type = term, name = price, desc = "购买单价", mod = all}
                    ,#f_column{type = term, name = sell, desc = "售卖单价", mod = all}
                    ,#f_column{type = int, name = radio, desc = "单次操作物品数量", mod = all, val = 1}
                    ,#f_column{type = kv, kv_type = {?MODULE, get, [type]}, name = type, desc = "背包类型", mod = all}
                    ,#f_column{type = kv, kv_type = bool, name = is_sell, desc = "能否售卖", mod = all}
                    ,#f_column{type = kv, kv_type = bool, name = is_pile, desc = "能否堆叠", mod = all}
                    ,#f_column{type = int, name = max_pile, desc = "堆叠上限", mod = all}
                    ,#f_column{type = int, name = capacity, desc = "容量", mod = all}
                    ,#f_column{type = int, name = end_time, desc = "过期时间（天）", mod = all}
                    ,#f_column{type = kv, kv_type = bool, name = is_board, desc = "是否公告", mod = all}
                    ,#f_column{type = int, name = day_buy, desc = "日限购", mod = all, val = 0}
            ]}
            ,{["玩法说明"], [
                #f_column{type = int, name = id, desc = "标签", primary = true, mod = client}
                ,#f_column{type = str, name = title, desc = "标签名", mod = client}
                ,#f_column{type = str, name = desc, desc = "内容", mod = client}
            ]}
            ,{["看板娘设置"], [
                #f_column{type = int, name = action_id, desc = "动作", mod = client}
                ,#f_column{type = str, name = content, desc = "对话", mod = client}
                ,#f_column{type = int, name = weight, desc = "权重", mod = client}
            ]}
        ]
    }.

get(type) ->
    [
        {"碎片", 0}
        , {"装备", 1}
        , {"道具", 2}
        , {"符文", 3}
    ];
get(_) ->
    [].