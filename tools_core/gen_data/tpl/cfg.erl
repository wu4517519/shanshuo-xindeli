%%----------------------------------------------------
%% 数据配置文件
%% @author {{author}}
%%----------------------------------------------------
-module({{name}}).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = {{name}}
        ,lua_name = {{name}}
        ,js_name = {{name}}
        ,desc = "配置数据"
        ,source = "{{name}}.xml"
        ,target = "{{name}}.erl"
        ,splitv = 1
        ,head_rows = 2
        ,inc = []
        ,callback = [
            {{get_const, undefined}, cb_fun, handle, {get_fun, ["常量配置"], "get_const(~ts) -> ~ts; %% ~ts", [key, val, desc]}}
        ]
        ,callback_cli = [
        ]
        ,sheet = [
            {["常量配置"], [
                    #f_column{type = atom, name = key, desc = "键", primary = true, mod = all}
                    ,#f_column{type = term, name = val, desc = "值", add_list_sign=false, mod = all}
                    ,#f_column{type = str, name = desc, desc = "描述", mod = all}
                ]}
        ]
    }.
