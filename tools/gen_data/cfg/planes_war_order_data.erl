%%----------------------------------------------------
%% 位面战令配置数据
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(planes_war_order_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = planes_war_order_data
        ,lua_name = planes_war_order_data
        ,desc = "位面战令配置数据"
        ,source = "planes_war_order_data.xml"
        ,target = "planes_war_order_data.erl"
        ,inc = ["common.hrl", "war_order.hrl", "gain.hrl", "quest.hrl"]
        ,callback = [
            {get_const, cb_fun, handle, {get_fun, ["常量配置"], "get_const(~s) -> ~s; %% ~ts", [label,val,desc]}}
            ,{{get_lev, "0"}, [{data_reverse, 1}], cb_fun, handle, {get_fun, ["等级奖励"], "get_lev({~ts, Exp}) when Exp >= ~ts -> ~ts;", [period, win_count, lev]}}
            ,{lev_reward_list, cb_fun, handle, {tuple_type, ["等级奖励"], period, lev}}
            ,{{get_lev_reward, "[]"}, cb_fun, handle, {get_tuple, ["等级奖励"], [period, lev], reward}}
            ,{{get_rmb_lev_reward, "[]"}, cb_fun, handle, {get_tuple, ["等级奖励"], [period, lev], rmb_reward}}
            ,{get_period_day, cb_fun, handle, {get_tuple, ["周期配置"], period, period_day}}
            ,{{get_score, "0"}, cb_fun, handle, {get_tuple, ["积分配置"], [period, floor, difficult], score}}
            ,{max_period, cb_fun, handle, {get_max, ["周期配置"], period}}
            ,{period_name, cb_fun, handle, {get_tuple, ["周期配置"], period, name}}
            ,{{charge, undefined}, cb_fun, handle, {get_tuple, ["进阶卡配置"], [period, charge_id], id}}
            ,{{get_card_award, "[]"}, cb_fun, handle, {get_tuple, ["进阶卡配置"], [period, id], reward}}
            ,{{get_buy_get, "0"}, cb_fun, handle, {get_tuple, ["进阶卡配置"], period, buy_get}}
        ]
        ,callback_cli = [
			{constant, cb_fun_lua, handle, {key_val, ["常量配置"], [label], all}},
            {lev_reward_list, cb_fun_lua, handle, {type_get_val, ["等级奖励"], [period,lev], all}},
            {advance_card_list, cb_fun_lua, handle, {type_get_val, ["进阶卡配置"], [period], all}},
			{period_day, cb_fun_lua, handle, {key_val, ["周期配置"], [period], all}}
        ]
        ,sheet = [
            {["常量配置"],[
                #f_column{type = term, name = label, desc = "常量标识", add_list_sign = false,mod = all}
                , #f_column{type = term, name = val, desc = "常量值", add_list_sign = false,mod = all}
                , #f_column{type = bstr, name = desc, desc = "描述", mod = client}
            ]}
            ,{["周期配置"], [
                #f_column{type = int, name = period, desc = "周期", mod = all}
                ,#f_column{type = int, name = period_day, desc = "周期天数", mod = all}
                ,#f_column{type = bstr, name = name, desc = "活动名称", mod = all}
            ]}
            ,{["积分配置"], [
                #f_column{type = int, name = period, desc = "周期", mod = all}
                ,#f_column{type = int, name = floor, desc = "层数", mod = all}
                ,#f_column{type = int, name = difficult, desc = "难度", mod = all}
                ,#f_column{type = int, name = score, desc = "获得积分", mod = all}
            ]}
            ,{["等级奖励"], [
                #f_column{type = int, name = period, desc = "周期", mod = all}
                ,#f_column{type = int, name = lev, desc = "奖励等级", mod = all}
                ,#f_column{type = int, name = win_count, desc = "积分", mod = all}
                ,#f_column{type = term, name = reward, desc = "普通奖励", mod = all}
                ,#f_column{type = term, name = rmb_reward, desc = "付费奖励", mod = all}
            ]}
            ,{["进阶卡配置"], [
                #f_column{type = int, name = period, desc = "周期", mod = all}
                ,#f_column{type = int, name = id, desc = "Id", mod = all}
                ,#f_column{type = int, name = charge_id, desc = "充值ID", mod = all}
                ,#f_column{type = bstr, name = name, desc = "名称", mod = all}
                ,#f_column{type = term, name = reward, desc = "奖励", mod = all}
                ,#f_column{type = int, name = buy_get, desc = "立得积分数", mod = all}
				,#f_column{type = term, name = client_reward_1, desc = "前端奖励1", mod = all}
                ,#f_column{type = term, name = client_reward_2, desc = "前端奖励2", mod = all}
            ]}
        ]
    }.
