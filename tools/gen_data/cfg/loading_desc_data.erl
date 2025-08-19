
%%----------------------------------------------------
%% 数据配置文件
%% @author 
%%----------------------------------------------------
-module(loading_desc_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = loading_desc_data
        ,lua_name = loading_desc_data
        ,desc = "配置数据"
        ,source = "loading_desc_data.xml"
        ,target = "loading_desc_data.erl"
        ,inc = []
        ,callback = [
        ]
        ,callback_cli = [
            {desc, cb_fun_lua, handle, {key_val, ["DATA"], [id], desc}}
        ]
        ,sheet = [
            {["DATA"], [
                    #f_column{type = int, name = id, desc = "ID", primary = true, mod = client}
                    ,#f_column{type = bstr, name = desc, desc = "描述", mod = client}
                ]}
        ]
    }.
