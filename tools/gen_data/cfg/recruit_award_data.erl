%%----------------------------------------------------
%% 数据配置文件
%% @author yzq<741287960@qq.com>
%%----------------------------------------------------
-module(recruit_award_data).
-export([cfg/0, get/1]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = recruit_award_data
        ,lua_name = recruit_award_data
        ,desc = "配置数据"
        ,source = "recruit_award_data.xml"
        ,target = "recruit_award_data.erl"
        ,inc = ["common.hrl", "dial.hrl"]
        ,callback = [
            {list, cb_fun, handle, {list, ["奖励配置"]}}
            ,{get, cb_fun, handle, {get_tuple, ["奖励配置"], id, [type, count, award]}}
            ,{const, cb_fun, handle, {get_tuple, ["常量配置"], key, val}}
        ]
        ,callback_cli = [
            {const, cb_fun_lua, handle, {key_val, ["常量配置"], key, [val, desc]}}
            ,{huoli, cb_fun_lua, handle, {key_val, ["奖励配置"], [id], all}}
        ]
        ,sheet = [
            {["常量配置"], [
                    #f_column{type = atom, name = key, desc = "标签", primary = true, mod = all}
                    ,#f_column{type = term, name = val, desc = "值", add_list_sign=false, mod = all}
                    ,#f_column{type = bstr, name = desc, desc = "描述", mod = all}
                ]},
            {["奖励配置"], [
                    #f_column{type = int, name = id, desc = "奖励id", mod = all}
                    ,#f_column{type = bstr, name = desc, desc = "描述",  mod = client}
                    ,#f_column{type = kv, name = type, kv_type = {?MODULE, get, [type]}, desc = "类型", mod = all}
                    ,#f_column{type = int, name = count, desc = "目标次数",  mod = all}
                    ,#f_column{type = term, name = award, desc = "奖励", mod = all}
                ]}
        ]
    }.

get(type) ->
    [
        {"钻石召唤", 0},
        {"月耀召唤", 200},
        {"神圣召唤", 300},
        {"天辉召唤", 400}
    ].