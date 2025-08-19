%%----------------------------------------------------
%% 数据配置文件
%% @author liufenglin
%%----------------------------------------------------
-module(escort_data).
-export([cfg/0
        ]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = escort_data
        ,lua_name = escort_data
        ,desc = "配置数据"
        ,source = "escort_data.xml"
        ,target = "escort_data.erl"
        ,inc = ["common.hrl"]
        ,callback = [
            {const, cb_fun, handle, {get_tuple, ["常量配置"], key, val}}
            ,{get_ref_rand_list, cb_fun, handle, {get_tuple, ["护送数据"], quality, rand_list}}
            ,{get_name, cb_fun, handle, {get_tuple, ["护送数据"], quality, title}}
            ,{{get_do_time, "0"}, cb_fun, handle, {get_tuple, ["护送数据"], quality, time}}
            ,{get_award, cb_fun, handle, {get_tuple, ["奖励"], [quality, lev], award}}
            ,{get_plunder_award, cb_fun, handle, {get_tuple, ["奖励"], [quality, lev], plunder_award}}
            ,{get_finish_expend, [{data_reverse, 1}], cb_fun, handle, {get_fun, ["加速完成"], "get_finish_expend(EndTime) when EndTime >= ~s -> ~s;", [end_time, expend]}}
        ]
        ,callback_cli = [
            {const, cb_fun_lua, handle, {key_val, ["常量配置"], key, [val, desc]}}
            ,{baseinfo, cb_fun_lua, handle, {key_val, ["护送数据"], quality, [quality, time, res, title]}}
            ,{finish, cb_fun_lua, handle, {list_val, ["加速完成"], all}}
            ,{explain, cb_fun_lua, handle, {key_val, ["玩法说明"], [id], all}}
            ,{rewards, cb_fun_lua, handle, {val_str, ["奖励"], [quality,lev],all}}
        ]
        ,sheet = [
            {["常量配置"], [
                    #f_column{type = atom, name = key, desc = "标签", primary = true, mod = all}
                    ,#f_column{type = term, name = val, desc = "值", add_list_sign=false, mod = all, val_cli="{}"}
                    ,#f_column{type = bstr, name = desc, desc = "描述", mod = all}
                ]}
            ,{["护送数据"], [
                    #f_column{type = int, name = quality, desc = "品质", mod = all}
                    ,#f_column{type = term, name = rand_list, desc = "刷新随机库", mod = all}
                    ,#f_column{type = int, name = time, desc = "护送持续时间", mod = all}
                    ,#f_column{type = bstr, name = res, desc = "雇佣兽资源", mod = client}
                    ,#f_column{type = bstr, name = title, desc = "名字", mod = all}
                ]}
            ,{["奖励"], [
                #f_column{type = int, name = quality, desc = "品质", mod = all}
                ,#f_column{type = int, name = lev, desc = "玩家等级", mod = all}
                ,#f_column{type = term, name = award, desc = "护送奖励", mod = all}
                ,#f_column{type = term, name = plunder_award, desc = "掠夺奖励", mod = all}
            ]}
            ,{["加速完成"], [
                #f_column{type = int, name = end_time, desc = "时间", mod = all}
                ,#f_column{type = term, name = expend, desc = "消耗", add_list_sign=false, mod = all}
            ]}
            ,{["玩法说明"], [
                #f_column{type = int, name = id, desc = "标签", primary = true, mod = client}
                ,#f_column{type = str, name = title, desc = "标签名", mod = client}
                ,#f_column{type = str, name = desc, desc = "内容", mod = client}
            ]}
        ]
    }.
