%%----------------------------------------------------
%% 新版战令数据配置文件
%% @author wujinhan<947537249@qq.com>
%%----------------------------------------------------
-module(holiday_new_war_order_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = holiday_new_war_order_data
        ,lua_name = holiday_new_war_order_data
        ,desc = "战令活动配置数据"
        ,source = "holiday_new_war_order_data.xml"
        ,target = "holiday_new_war_order_data.erl"
        ,inc = ["common.hrl", "new_war_order.hrl", "gain.hrl", "quest.hrl"]
        ,callback = [
            {get_const, cb_fun, handle, {get_fun, ["常量配置"], "get_const(~s) -> ~s; %% ~ts", [label,val,desc]}}
            ,{get_reward, cb_fun, handle, {get_tuple, ["每日任务", "每周任务"], goal_id, award}}
            ,{{get_quest, undefined}, cb_fun, handle, {get_record, ["每日任务", "每周任务"], goal_id, new_war_order_data, all}}
            ,{day_quest_list, cb_fun, handle, {record_type, ["每日任务"], [period, day], new_war_order_data, [goal_id, quest_type, day, min_lev, max_lev, progress]}}
            ,{week_quest_list, cb_fun, handle, {record_type, ["每周任务"], period, new_war_order_data, [goal_id, quest_type, min_day, max_day, min_lev, max_lev, progress]}}
            ,{{week_start_day, "[]"}, cb_fun, handle, {tuple_type, ["每周任务"], period, min_day}}
            ,{{get_exp_item, undefined}, cb_fun, handle, {get_tuple, ["周期配置"], period, exp_id}}
            ,{get_period_day, cb_fun, handle, {get_tuple, ["周期配置"], period, period_day}}
            ,{get_icon, cb_fun, handle, {get_tuple, ["周期配置"], period, icon_id}}
            ,{period_name, cb_fun, handle, {get_tuple, ["周期配置"], period, name}}
            ,{max_period, cb_fun, handle, {get_max, ["周期配置"], period}}
            ,{{open_cond, "[]"}, cb_fun, handle, {get_tuple, ["周期配置"], period, open_cond}}
            ,{{get_lev, undefined}, [{data_reverse, 1}], cb_fun, handle, {get_fun, ["等级奖励"], "get_lev({~ts, Exp, Lev}) when Exp >= ~ts andalso Lev >= ~ts andalso Lev =< ~ts -> ~ts;", [period, exp, min_lev, max_lev, lev]}}
            ,{lev_reward_list, cb_fun, handle, {tuple_type, ["等级奖励"], period, lev}}
            ,{{get_lev_reward, "[]"}, cb_fun, handle, {get_fun, ["等级奖励"], "get_lev_reward({~ts, Lev, RLev}) when Lev =:= ~ts andalso RLev >= ~ts andalso RLev =< ~ts -> ~ts;", [period, lev, min_lev, max_lev, reward]}}
            ,{{get_rmb_lev_reward, "[]"}, cb_fun, handle, {get_fun, ["等级奖励"], "get_rmb_lev_reward({~ts, Lev, RLev}) when Lev =:= ~ts andalso RLev >= ~ts andalso RLev =< ~ts -> ~ts;", [period, lev, min_lev, max_lev, rmb_reward]}}
            ,{{charge, undefined}, cb_fun, handle, {get_tuple, ["进阶卡配置"], [period, charge_id], id}}
            ,{{get_card_award, "[]"}, cb_fun, handle, {get_tuple, ["进阶卡配置"], [period, id], reward}}
        ]
        ,callback_cli = [
            {constant, cb_fun_lua, handle, {key_val, ["常量配置"], [label], all}},
            {lev_reward_list, cb_fun_lua, handle, {type_get_val, ["等级奖励"], [period,lev], all}},
            {day_task_list, cb_fun_lua, handle, {type_get_val, ["每日任务"], [period,goal_id], all}},
            {week_task_list, cb_fun_lua, handle, {type_get_val, ["每周任务"], [period,goal_id], all}},
            {advance_card_list, cb_fun_lua, handle, {type_get_val, ["进阶卡配置"], [period], all}}
        ]
        ,sheet = [
            {["常量配置"],[
                #f_column{type = term, name = label, desc = "常量标识", add_list_sign = false,mod = all}
                , #f_column{type = term, name = val, desc = "常量值", add_list_sign = false,mod = all}
                , #f_column{type = bstr, name = desc, desc = "描述", mod = all}
            ]}
            ,{["周期配置"], [
                #f_column{type = int, name = period, desc = "周期", mod = all}
                ,#f_column{type = term, name = open_cond, desc = "开启条件", mod = all}
                ,#f_column{type = int, name = exp_id, desc = "经验物品ID", mod = all}
                ,#f_column{type = int, name = period_day, desc = "周期天数", mod = all}
                ,#f_column{type = int, name = icon_id, desc = "图标ID", mod = all}
                ,#f_column{type = bstr, name = name, desc = "活动名称", mod = all}
            ]}
            ,{["等级奖励"], [
                #f_column{type = int, name = period, desc = "周期", mod = all}
                ,#f_column{type = int, name = lev, desc = "达到等级", mod = all}
                ,#f_column{type = int, name = exp, desc = "解锁经验", mod = all}
                ,#f_column{type = int, name = min_lev, desc = "开启等级下限", mod = all}
                ,#f_column{type = int, name = max_lev, desc = "开启等级上限", mod = all}
                ,#f_column{type = term, name = reward, desc = "普通奖励", mod = all}
                ,#f_column{type = term, name = rmb_reward, desc = "付费奖励", mod = all}
            ]}
            ,{["每日任务"], [
                #f_column{type = int, name = period, desc = "周期", mod = all}
                ,#f_column{type = int, name = goal_id, desc = "目标ID", mod = all}
                ,#f_column{type = kv, kv_type = quest_type, name = quest_type, desc = "任务类型", val = "7", mod = all}
                ,#f_column{type = int, name = day, desc = "开启天数", mod = all}
                ,#f_column{type = int, name = min_lev, desc = "开启等级下限", mod = all}
                ,#f_column{type = int, name = max_lev, desc = "开启等级上限", mod = all}
                ,#f_column{type = bstr, name = title, desc = "任务标题", mod = client}
                ,#f_column{type = bstr, name = desc, desc = "任务描述", mod = client}
                , #f_column{desc = "达成条件", type = func, name = progress, width = 360, spilt_str = ";", type_func = {quest_data, progress},
                    fields = [
                        #f_column{desc = "服务端事件", type = term, name = label, add_list_sign = false}
                        , #f_column{desc = "客户端标签", type = str, name = cli_label, mod = client}
                        , #f_column{desc = "目标值", type = int, name = target, mod = all}
                        , #f_column{desc = "目标需求值", type = int, name = target_val, mod = all}
                        , #f_column{desc = "服务端附加参数", type = term, name = param, add_list_sign = false}
                        , #f_column{desc = "客户端附加参数", type = term, name = param, add_list_sign = false, mod = client}
                    ],
                    valid_list = [
                        {atom, integer, integer},
                        {atom, integer, integer, term},
                        {atom, atom, integer, integer, term}
                    ],
                    comment = "{事件标签, 目标值, 目标需求值, 附加参数} 或 {服务端事件标签, 服务端事件标签, 目标值, 目标需求值, 附加参数}\n"
                    "事件标签/服务端事件标签/客户端事件标签：英文字符串；\n"
                    "目标值：整数\n"
                    "目标需求值：整数\n"
                    "附加参数需要用“[]”包括，其中每一项需要用“{}”包括：[{monitor}, {type, 1}]\n"
                    "多个任务目标用“;”（分号）分隔，例如: {evt_get_item, 10001, 1, [{monitor}]};{evt_use_item, 10001, 1, [{type, 1}]}",
                    mod = all
                }
                ,#f_column{type = int, name = show_icon, desc = "客户端使用效果", mod = client}
                ,#f_column{type = term, name = award, desc = "奖励内容", mod = all}
                ,#f_column{type = int, name = id, desc = "标志位", mod = client}
            ]}
            ,{["每周任务"], [
                #f_column{type = int, name = period, desc = "周期", mod = all}
                ,#f_column{type = int, name = goal_id, desc = "目标ID", mod = all}
                ,#f_column{type = kv, kv_type = quest_type, name = quest_type, desc = "任务类型", val = "8", mod = all}
                ,#f_column{type = int, name = min_day, desc = "开启天数下限", mod = all}
                ,#f_column{type = int, name = max_day, desc = "开启天数上限", mod = all}
                ,#f_column{type = int, name = min_lev, desc = "开启等级下限", mod = all}
                ,#f_column{type = int, name = max_lev, desc = "开启等级上限", mod = all}
                ,#f_column{type = bstr, name = title, desc = "任务标题", mod = client}
                ,#f_column{type = bstr, name = desc, desc = "任务描述", mod = client}
                , #f_column{desc = "达成条件", type = func, name = progress, width = 360, spilt_str = ";", type_func = {quest_data, progress},
                    fields = [
                        #f_column{desc = "服务端事件", type = term, name = label, add_list_sign = false}
                        , #f_column{desc = "客户端标签", type = str, name = cli_label, mod = client}
                        , #f_column{desc = "目标值", type = int, name = target, mod = all}
                        , #f_column{desc = "目标需求值", type = int, name = target_val, mod = all}
                        , #f_column{desc = "服务端附加参数", type = term, name = param, add_list_sign = false}
                        , #f_column{desc = "客户端附加参数", type = term, name = param, add_list_sign = false, mod = client}
                    ],
                    valid_list = [
                        {atom, integer, integer},
                        {atom, integer, integer, term},
                        {atom, atom, integer, integer, term}
                    ],
                    comment = "{事件标签, 目标值, 目标需求值, 附加参数} 或 {服务端事件标签, 服务端事件标签, 目标值, 目标需求值, 附加参数}\n"
                    "事件标签/服务端事件标签/客户端事件标签：英文字符串；\n"
                    "目标值：整数\n"
                    "目标需求值：整数\n"
                    "附加参数需要用“[]”包括，其中每一项需要用“{}”包括：[{monitor}, {type, 1}]\n"
                    "多个任务目标用“;”（分号）分隔，例如: {evt_get_item, 10001, 1, [{monitor}]};{evt_use_item, 10001, 1, [{type, 1}]}",
                    mod = all
                }
                ,#f_column{type = int, name = show_icon, desc = "客户端使用效果", mod = client}
                ,#f_column{type = term, name = award, desc = "奖励内容", mod = all}
                ,#f_column{type = int, name = id, desc = "标志位", mod = client}
            ]}
            ,{["进阶卡配置"], [
                #f_column{type = int, name = period, desc = "周期", mod = all}
                ,#f_column{type = int, name = id, desc = "Id", mod = all}
                ,#f_column{type = int, name = charge_id, desc = "充值ID", mod = all}
                ,#f_column{type = bstr, name = name, desc = "名称", mod = all}
                ,#f_column{type = term, name = reward, desc = "奖励", mod = all}
                ,#f_column{type = term, name = reward_1, desc = "奖励1", mod = all}
                ,#f_column{type = term, name = reward_2, desc = "奖励2", mod = all}
            ]}
        ]
    }.
