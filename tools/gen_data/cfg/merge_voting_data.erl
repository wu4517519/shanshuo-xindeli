%%----------------------------------------------------
%% 数据配置文件
%% @author xxxx@xxx.xxx
%%----------------------------------------------------
-module(merge_voting_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    TimeComment = "{年, 月, 日, 时, 分, 秒}",
    #data_cfg{
        name = merge_voting_data
        ,lua_name = merge_voting_data
        ,js_name = merge_voting_data
        ,desc = "配置数据"
        ,source = "merge_voting_data.xml"
        ,target = "merge_voting_data.erl"
        ,splitv = 1
        ,head_rows = 1
        ,inc = []
        ,callback = [
            {{get_const, undefined}, cb_fun, handle, {get_fun, ["常量配置"], "get_const(~ts) -> ~ts; %% ~ts", [key, val, desc]}}
            ,{get_voting, cb_fun, handle, {tuple_list, ["合服投票"], [id, start_time, end_time, voting_pz, board_time]}}
            ,{get_vip_points, cb_fun, handle, {get_tuple, ["vip加成"], lev, vip_add}}
        ]
        ,callback_cli = [
            {const, cb_fun_lua, handle, {key_val, ["常量配置"], [key], all}}
            ,{voting, cb_fun_lua, handle, {key_val, ["合服投票"], [id], all}}
            ,{vip_points, cb_fun_lua, handle, {key_val, ["vip加成"], [lev], all}}
        ]
        ,sheet = [
            {["常量配置"], [
                    #f_column{type = atom, name = key, desc = "键", primary = true, mod = all}
                    ,#f_column{type = term, name = val, desc = "值", add_list_sign=false, mod = all}
                    ,#f_column{type = str, name = desc, desc = "描述", mod = all}
                ]}
            ,{["合服投票"], [
                #f_column{type = int, name = id, desc = "投票唯一id", mod = all}
                ,#f_column{type = term, name = start_time, desc = "投票开始时间", add_list_sign = false, comment = TimeComment}
                ,#f_column{type = term, name = end_time, desc = "投票结束时间", add_list_sign = false, comment = TimeComment}
                ,#f_column{type = term, name = voting_pz, desc = "平台和区号", comment = "{平台，区号}", mod = all}
                ,#f_column{type = int, name = board_time, desc = "结果展示时长（小时）", mod = all}
            ]}
            ,{["vip加成"], [
                #f_column{type = int, name = lev, desc = "vip等级", mod = all}
                ,#f_column{type = int, name = vip_add, desc = "vip加成", mod = all}
            ]}
        ]
    }.
