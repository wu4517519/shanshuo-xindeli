
%%----------------------------------------------------
%% 数据配置文件
%% @author 
%%----------------------------------------------------
-module(effect_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = effect_data
        ,lua_name = effect_data
        ,desc = "特效配置"
        ,source = "effect_data.xml"
        ,target = "effect_data.erl"
        ,inc = []
        ,callback = [
        ]
        ,callback_cli = [
            {effect_info, cb_fun_lua, handle, {key_val, ["特效配置"], [id], effect_res}}   
        ]
        ,callback_json = [
            {effect_info, cb_fun_json, handle, {key_val, ["特效配置"], [id], effect_res}}   
        ]
        ,sheet = [
            {["特效配置"], [
                    #f_column{type = int, name = id, desc = "特效ID", mod = client}
                    ,#f_column{type = bstr, name = effect_res , desc = "特效资源", mod = client}
                    ,#f_column{type = bstr, name = des , desc = "特效描述" }
                ]}
        ]
    }.
