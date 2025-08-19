%%----------------------------------------------------
%% 数据配置文件
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(cluster_dynamic_group_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = cluster_dynamic_group_data
        ,lua_name = cluster_dynamic_group_data
        ,js_name = cluster_dynamic_group_data
        ,desc = "配置数据"
        ,source = "cluster_dynamic_group_data.xml"
        ,target = "cluster_dynamic_group_data.erl"
        ,splitv = 1
        ,head_rows = 2
        ,inc = []
        ,callback = [
            {{get_const, undefined}, cb_fun, handle, {get_fun, ["常量配置"], "get_const(~ts) -> ~ts; %% ~ts", [key, val, desc]}}
            ,{{get, undefined}, cb_fun, handle, {get_fun, ["分组配置"], "get({~ts,WLev}) when WLev >= ~ts andalso WLev =< ~ts -> ~ts;", [type, min_lev, max_lev, {rec, new_map, all}]}}
        ]
        ,callback_cli = [
        ]
        ,sheet = [
            {["常量配置"], [
                    #f_column{type = atom, name = key, desc = "键", primary = true, mod = all}
                    ,#f_column{type = term, name = val, desc = "值", add_list_sign=false, mod = all}
                    ,#f_column{type = str, name = desc, desc = "描述", mod = all}
                ]}
            ,{["分组配置"], [
                    #f_column{type = nstr, name = type, desc = "分组类型"}
                    ,#f_column{type = int, name = min_lev, desc = "等级下限"}
                    ,#f_column{type = int, name = max_lev, desc = "等级上限"}
                    ,#f_column{type = int, name = group_lev, desc = "分组等级"}
                    ,#f_column{type = int, name = num, desc = "数量"}
                    ,#f_column{type = int, name = min_num, desc = "最小数量"}
                ]}
        ]
    }.
