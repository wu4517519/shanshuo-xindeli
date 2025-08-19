%%----------------------------------------------------
%% 数据配置文件
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(face_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = face_data
        ,lua_name = face_data
        ,desc = "配置数据"
        ,source = "face_data.xml"
        ,target = "face_data.erl"
        ,inc = []
        ,callback = [
        ]
        ,callback_cli = [
             {biaoqing, cb_fun_lua, handle, {key_val, ["DATA"], [id], all}}
        ]
        ,sheet = [
            {["DATA"], [
                    #f_column{type = int, name = id, desc = "ID", primary = true, mod = client}
                    ,#f_column{type = bstr, name = name, desc = "资源ID", mod = client}
                    ,#f_column{type = int, name = width, desc = "宽", mod = client}
                    ,#f_column{type = int, name = height, desc = "高", mod = client}
                ]}
        ]
    }.
