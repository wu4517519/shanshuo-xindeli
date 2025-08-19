
%%----------------------------------------------------
%% 特权配置文件
%% @author yzq
%%----------------------------------------------------
-module(privilege_data).
-export([cfg/0, get/1]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = privilege_data
        ,lua_name = privilege_data
        ,desc = "无尽试炼"
        ,source = "privilege_data.xml"
        ,target = "privilege_data.erl"
        ,inc = ["common.hrl", "privilege.hrl"]
        ,callback = [
            {{get_const, undefined}, cb_fun, handle, {get_fun, ["常量配置"], "get_const(~ts) -> ~ts; %% ~ts", [key, val, desc]}}
            ,{get, cb_fun, handle, {get_record, ["特权礼包"], id, privilege_data, all}}
            ,{get_privilege, cb_fun, handle, {get_record, ["特权配置"], id, new_map, all}}
            ,{{charge, undefined}, cb_fun, handle, {get_tuple, ["特权礼包"], charge_id, id}}
            ,{{fast_combat, undefined}, cb_fun, handle, {get_tuple, ["快速作战特权消耗"], key, cost}}
            ,{fast_combat_max, cb_fun, handle, {get_max, ["快速作战特权消耗"], key}}
            ,{gift_reward, cb_fun, handle, {get_fun, ["特权礼包奖励"], "gift_reward({~ts, Lev}) when Lev >= ~ts andalso Lev =< ~ts -> ~ts;", [id, min, max, reward]}}
        ]
        ,callback_cli = [
            {const, cb_fun_lua, handle, {key_val, ["常量配置"], key, [val, desc]}}
            ,{fast_combat_cost, cb_fun_lua, handle, {key_val, ["快速作战特权消耗"], key, [cost]}}
            ,{privilege_data, cb_fun_lua, handle, {key_val, ["特权礼包"], id, all}}
            ,{privilege_award, cb_fun_lua, handle, {type_val, ["特权礼包奖励"], [id], [min, max, reward]}}
        ]
        ,sheet = [
            {["常量配置"],[
                #f_column{type = term, name = key, desc = "常量标识", add_list_sign = false,mod = all}
                ,#f_column{type = term, name = val, desc = "常量值", add_list_sign = false,mod= all}
                ,#f_column{type = bstr, name = desc, desc = "描述", mod = client}
            ]}
            ,{["特权礼包"], [
                #f_column{type = int, name = id, desc = "ID", mod = all}
                ,#f_column{type = bstr, name = name, desc = "名称", mod = all}
                ,#f_column{type = kv, name = pay_type, desc = "支付方式", kv_type = [{"人民币", 1}, {"钻石", 2}], mod = all}
                ,#f_column{type = int, name = charge_id, desc = "充值ID", mod = all}
                ,#f_column{type = int, name = loss, desc = "消耗", mod = all}
                ,#f_column{type = kv, name = limit_type, desc = "限购类型", kv_type = {?MODULE, get, [limit_type]}, mod = all}
                ,#f_column{type = int, name = limit_day, desc = "限购天数", mod = all}
                ,#f_column{type = int, name = title_type, desc = "标题类型", mod = client}
                ,#f_column{type = bstr, name = desc, desc = "说明文本", mod = client}
                ,#f_column{type = bstr, name = icon_id, desc = "图标ID", mod = client}
                ,#f_column{type = int, name = limit_lev, desc = "等级限制", mod = all}
                ,#f_column{type = int, name = sort_id, desc = "排序id", mod = client}
            ]}
            ,{["特权礼包奖励"], [
                #f_column{type = int, name = id, desc = "礼包ID", mod = all}
                ,#f_column{type = int, name = min, desc = "等级下限", mod = all}
                ,#f_column{type = int, name = max, desc = "等级上限", mod = all}
                ,#f_column{type = term, name = reward, desc = "奖励", mod = all}
            ]}
            ,{["特权配置"], [
                #f_column{type = int, name = id, desc = "ID", mod = all}
                ,#f_column{type = bstr, name = name, desc = "名称", mod = all}
                ,#f_column{type = kv, name = expire_type, desc = "时效类型", kv_type = {?MODULE, get, [expire]}}
                ,#f_column{type = int, name = expire_time, desc = "过期天数", mod = all}
                ,#f_column{type = bstr, name = desc, desc = "说明文本", mod = client}
            ]}
            ,{["快速作战特权消耗"], [
                #f_column{type = int, name = key, desc = "额外次数", mod = all}
                ,#f_column{type = int, name = cost, desc = "消耗", mod = all}
            ]}
        ]
    }.

get(limit_type) ->
    [
        {"永久限购", 0}
        , {"日限购", 1}
    ];
get(expire) ->
    [
        {"永久", 0}
        ,{"过期-天数", 1}
    ];
get(_) ->
    [].