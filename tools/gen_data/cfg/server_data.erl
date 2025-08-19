
%%----------------------------------------------------
%% 数据配置文件
%% @author 
%%----------------------------------------------------
-module(server_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = server_data
        ,lua_name = server_data
        ,desc = "服务器名配置"
        ,source = "server_data.xml"
        ,target = "server_data.erl"
        ,inc = []
        ,callback = [
        ]
        ,callback_cli = [
            {name, cb_fun_lua, handle, {type_get_val, ["服务器名"], [id, platform], name}}   
        ]
        ,sheet = [
            {["服务器名"], [
                    #f_column{type = int, name = id, desc = "区号", mod = client}
                    ,#f_column{type = int, name = platform, desc = "平台", mod = client}
                    ,#f_column{type = bstr, name = name , desc = "区名", mod = client}
                ]}
        ]
    }.