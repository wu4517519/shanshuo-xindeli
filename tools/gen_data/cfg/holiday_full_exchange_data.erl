
%%----------------------------------------------------
%% 数据配置文件
%% 满减商城
%% @author 
%%----------------------------------------------------
-module(holiday_full_exchange_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = holiday_full_exchange_data
        ,lua_name = holiday_full_exchange_data
        ,desc = "配置数据"
        ,source = "holiday_full_exchange_data.xml"
        ,target = "holiday_full_exchange_data.erl"
        ,inc = []
        ,callback = [
            {{get, "0"}, cb_fun, handle, {get_fun, ["满减配置"], "get(Price) when Price >= ~ts andalso Price =< ~ts -> ~ts;", [min, max, val]}}
        ]
        ,callback_cli = [
            {holiday_full_exchange, cb_fun_lua, handle, {key_val, [ "满减配置"], [min], all}}
        ]
        ,callback_json = [
        ]
        ,sheet = [
            {["满减配置"], [
                #f_column{type = int, name = min, desc = "总价最小值", mod = all}
                ,#f_column{type = int, name = max, desc = "总价最大值", mod = all}
                ,#f_column{type = int, name = val, desc = "满减值", mod = all}
            ]}
        ]
    }.
