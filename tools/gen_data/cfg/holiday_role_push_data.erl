%%----------------------------------------------------
%% 数据配置文件
%% @author 
%%----------------------------------------------------
-module(holiday_role_push_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = holiday_role_push_data
        ,lua_name = holiday_role_push_data
        ,desc = "配置数据"
        ,source = "holiday_role_push_data.xml"
        ,target = "holiday_role_push_data.erl"
        ,inc = []
        ,callback = [
            {get_all, cb_fun, handle, {tuple_list, ["DATA"], [id, start_time, end_time, conds]}}
            ,{get_const, cb_fun, handle, {get_fun, ["常量配置"], "get_const(~s) -> ~s; %% ~s", [key,val,desc]}}
        ]
        ,callback_cli = [
            {constant, cb_fun_lua, handle, {key_val, ["常量配置"], key, [val, desc]}},
            {push_list, cb_fun_lua, handle, {key_val, ["DATA"], id, [jump_id]}}
        ]
        ,callback_json = [
        ]
        ,sheet = [
            {["DATA"], [
                #f_column{type = int, name = id, desc = "推送id", primary = true, mod = all}
                ,#f_column{type = term, name = start_time, desc = "开始时间", add_list_sign = false}
                ,#f_column{type = term, name = end_time, desc = "结束时间", add_list_sign = false}
                ,#f_column{type = term, name = conds, desc = "推送条件", val = "[]", mod = all}
                ,#f_column{type = int, name = jump_id, desc = "跳转id", primary = true, mod = client}
            ]}
            ,{["常量配置"], [
                #f_column{type = atom, name = key, desc = "键", primary = true, mod = all}
                ,#f_column{type = term, name = val, desc = "值", add_list_sign=false, mod = all}
                ,#f_column{type = str, name = desc, desc = "描述", mod = client}
            ]}
        ]
    }.
