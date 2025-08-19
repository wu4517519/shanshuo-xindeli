%%----------------------------------------------------
%% 数据配置文件
%% @author xxxx@xxx.xxx
%%----------------------------------------------------
-module(repair_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = repair_data
        ,lua_name = repair_data
        ,js_name = repair_data
        ,desc = "配置数据"
        ,source = "repair_data.xml"
        ,target = "repair_data.erl"
        ,splitv = 1
        ,head_rows = 2
        ,inc = []
        ,callback = [
            {{get_4_5, 0}, cb_fun, handle, {get_tuple, ["4月5号补尝"], [rid, srv_id], num}}
        ]
        ,callback_cli = [
        ]
        ,sheet = [
            {["4月5号补尝"], [
                    #f_column{type = int, name = rid, desc = "角色id", primary = true, mod = all}
                    ,#f_column{type = bstr, name = srv_id, desc = "服务器id", primary=true, mod = all}
                    ,#f_column{type = int, name = num, desc = "次数", mod = all}
                ]}
        ]
    }.
