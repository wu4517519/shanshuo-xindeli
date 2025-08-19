%%----------------------------------------------------
%% 数据配置文件
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_personal_fire_gift_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = holiday_personal_fire_gift_data
        ,lua_name = holiday_personal_fire_gift_data
        ,desc = "触发礼包配置数据"
        ,source = "holiday_personal_fire_gift_data.xml"
        ,target = "holiday_personal_fire_gift_data.erl"
        ,inc = []
        ,callback = [
            {{get_const, undefined}, cb_fun, handle, {get_fun, ["常量配置"], "get_const(~ts) -> ~ts; %% ~ts", [key, val, desc]}}
            , {gift_list, cb_fun, handle, {tuple_list, ["data"], [id, fire_cond, mapping_cond]}}
            , {get_gift_info, cb_fun, handle, {get_tuple, ["data"], id, [zone_id, charge_id, limit_time, limit_count]}}
            , {{get_award, "[]"}, cb_fun, handle, {get_tuple, ["data"], id, award}}
        ]
        ,callback_cli = [
                {gift_info, cb_fun_lua, handle, {key_val, ["data"],id, all}}
        ]
        ,sheet = [
            {["常量配置"],[
                #f_column{type = term, name = key, desc = "常量标识", add_list_sign = false,mod = all}
                ,#f_column{type = term, name = val, desc = "常量值", add_list_sign = false,mod= all}
                ,#f_column{type = bstr, name = desc, desc = "描述", mod = client}
            ]}
            ,{["data"], [
                #f_column{type = int, name = id, desc = "id", mod = all}
                ,#f_column{type = int, name = zone_id, desc = "组id", mod = all}
                ,#f_column{type = int, name = charge_id, desc = "充值id", mod = all}
                ,#f_column{type = term, name = award, desc = "商品", mod = all}
                ,#f_column{type = int, name = price, desc = "价格", mod = all}
                ,#f_column{type = int, name = limit_time, val = "0", desc = "限购时间（秒）", mod = all}
                ,#f_column{type = int, name = limit_count, val = "0", desc = "限购次数", mod = all}
                ,#f_column{type = term, name = fire_cond, desc = "触发条件", mod = all}
                ,#f_column{type = term, name = mapping_cond, desc = "限制条件", mod = all}
                ,#f_column{type = int, name = art_words, desc = "返利艺术字", mod = all}
            ]}
        ]
    }.
