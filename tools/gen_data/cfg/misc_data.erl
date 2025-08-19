%%----------------------------------------------------
%% 数据配置文件
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(misc_data).
-export([cfg/0, get/1]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = misc_data
        ,lua_name = misc_data
        ,desc = "配置数据"
        ,source = "misc_data.xml"
        ,target = "misc_data.erl"
        ,inc = []
        ,callback = [
            {{get_const, undefined}, cb_fun, handle, {get_fun, ["常量配置"], "get_const(~ts) -> ~ts; %% ~ts", [key, val, desc]}}
            ,{list_time, [{data_reverse, 1}], cb_fun, handle, {tuple_list, ["时间福利"], time}}
            ,{get_time_items, cb_fun, handle, {get_tuple, ["时间福利"], index, [time, items]}}
            ,{list_ids, [{data_reverse, 1}], cb_fun, handle, {tuple_list, ["时间福利"], index}}
            ,{gift_info, cb_fun, handle, {tuple_list, ["循环礼包"], [charge_id, val]}}
            ,{{loop_gift, undefined}, cb_fun, handle, {get_tuple, ["循环礼包"], charge_id, [gift_type, limit_count]}}
            ,{{loop_gift_reward, "[]"}, cb_fun, handle, {get_fun, ["循环礼包奖励"], "loop_gift_reward({~ts, OpenDay, RegTime}) when OpenDay >= ~ts andalso OpenDay =< ~ts andalso RegTime >= ~ts andalso RegTime =< ~ts -> ~ts;", [charge_id, min, max, reg_min, reg_max, reward]}}
        ]
        ,callback_cli = [
            {const, cb_fun_lua, handle, {key_val, ["常量配置"], key, [val, desc]}}
            ,{get_time_items, cb_fun_lua, handle, {key_val, ["时间福利"], [index], all}}
            ,{cycle_gift_info, cb_fun_lua, handle, {type_get_val, ["循环礼包"], [gift_type,charge_id], all}}
            ,{cycle_gift_reward, cb_fun_lua, handle, {type_get_val, ["循环礼包奖励"], [charge_id,sort_id], all}}
        ]
        ,callback_json = [
            {const, cb_fun_json, handle, {key_val, ["常量配置"], key, [val, desc]}}
            ,{get_time_items, cb_fun_json, handle, {key_val, ["时间福利"], [index], all}}
        ]
        ,sheet = [
            {["常量配置"], [
                    #f_column{type = atom, name = key, desc = "键", primary = true, mod = all}
                    ,#f_column{type = term, name = val, desc = "值", add_list_sign=false, mod = all}
                    ,#f_column{type = str, name = desc, desc = "描述", mod = all}
                ]}
            ,{["时间福利"], [
                    #f_column{type = int, name = index, desc = "ID",mod = client}
                    ,#f_column{type = int, name = time, desc = "时间(秒)", mod = all}
                    ,#f_column{type = term, name = items, desc = "奖励",mod = all}
            ]}
            ,{["循环礼包"], [
                    #f_column{type = int, name = charge_id, desc = "充值ID",mod = all}
                    ,#f_column{type = bstr, name = gift_name, desc = "礼包名称",mod = all}
                    ,#f_column{type = kv, name = gift_type, desc = "循环类型", kv_type = {?MODULE, get, [gift_type]}, mod = all}
                    ,#f_column{type = int, name = val, desc = "直购金额", mod = all}
                    ,#f_column{type = int, name = limit_count, desc = "可购数量", mod = all}
                    ,#f_column{type = int, name = sort_id, desc = "排序", mod = client}
            ]}
            ,{["循环礼包奖励"], [
                #f_column{type = int, name = charge_id, desc = "充值ID", mod = all}
                ,#f_column{type = int, name = min, desc = "开服天数下限", mod = all}
                ,#f_column{type = int, name = max, desc = "开服天数上限", mod = all}
                ,#f_column{type = term, name = reward, desc = "奖励", mod = all}
                ,#f_column{type = int, name = sort_id, desc = "顺序ID", mod = client}
                ,#f_column{type = bstr, name = res_id, desc = "图标资源", mod = client}
                ,#f_column{type = int, name = reg_max, desc = "注册时间戳上限", val = "2000000000", def_cli_val = 2000000000, mod = all}
                ,#f_column{type = int, name = reg_min, desc = "注册时间戳下限", val = "0", mod = all}
            ]}
        ]
    }.

get(gift_type) ->
    [    {"周循环", 1}
        , {"月循环", 2}
    ].