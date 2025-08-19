%%----------------------------------------------------
%% 新七日目标数据配置文件
%% @author yzq
%%----------------------------------------------------
-module(holiday_war_order_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = holiday_war_order_data
        ,lua_name = holiday_war_order_data
        ,desc = "战令活动配置数据"
        ,source = "holiday_war_order_data.xml"
        ,target = "holiday_war_order_data.erl"
        ,inc = ["common.hrl", "war_order.hrl", "gain.hrl", "quest.hrl"]
        ,callback = [
            {get_const, cb_fun, handle, {get_fun, ["常量配置"], "get_const(~s) -> ~s; %% ~ts", [label,val,desc]}}
            ,{get_reward, cb_fun, handle, {get_tuple, ["每日任务", "每周任务", "周期任务"], goal_id, award}}
            ,{{get_quest, undefined}, cb_fun, handle, {get_record, ["每日任务", "每周任务", "周期任务"], goal_id, war_order_data, all}}
            ,{day_quest_list, cb_fun, handle, {record_type, ["每日任务"], [period, day], war_order_data, [goal_id, quest_type, day, progress]}}
            ,{week_quest_list, cb_fun, handle, {record_type, ["每周任务"], period, war_order_data, [goal_id, quest_type, min_day, max_day, progress]}}
            ,{period_quest_list, cb_fun, handle, {record_type, ["周期任务"], period, war_order_data, [goal_id, quest_type, progress]}}
            ,{{get_exp_item, undefined}, cb_fun, handle, {get_tuple, ["周期配置"], period, exp_id}}
            ,{{get_day_exp, "0"}, cb_fun, handle, {get_tuple, ["周期配置"], period, day_exp}}
            ,{get_icon, cb_fun, handle, {get_tuple, ["周期配置"], period, icon_id}}
            ,{period_list, cb_fun, handle, {tuple_list, ["周期配置"], [period, start_time, end_time]}}
            ,{period_name, cb_fun, handle, {get_tuple, ["周期配置"], period, name}}
            ,{max_period, cb_fun, handle, {get_max, ["周期配置"], period}}
            ,{get_exp_val, cb_fun, handle, {get_tuple, ["周期配置"], period, exp_val}}
            ,{{open_cond, "[]"}, cb_fun, handle, {get_tuple, ["周期配置"], period, open_cond}}
            ,{{get_lev, undefined}, [{data_reverse, 1}], cb_fun, handle, {get_fun, ["等级奖励"], "get_lev({~ts, Exp}) when Exp >= ~ts -> ~ts;", [period, exp, lev]}}
            ,{lev_reward_list, cb_fun, handle, {tuple_type, ["等级奖励"], period, lev}}
            ,{get_lev_exp, cb_fun, handle, {get_tuple, ["等级奖励"], [period, lev], exp}}
            ,{{get_lev_reward, "[]"}, cb_fun, handle, {get_tuple, ["等级奖励"], [period, lev], reward}}
            ,{{get_rmb_lev_reward, "[]"}, cb_fun, handle, {get_tuple, ["等级奖励"], [period, lev], rmb_reward}}
            ,{{charge, undefined}, cb_fun, handle, {get_tuple, ["进阶卡配置"], [period, charge_id], id}}
            ,{{get_card_award, "[]"}, cb_fun, handle, {get_tuple, ["进阶卡配置"], [period, id], reward}}
        ]
        ,callback_cli = [
            {constant, cb_fun_lua, handle, {key_val, ["常量配置"], [label], all}},
            {lev_reward_list, cb_fun_lua, handle, {type_get_val, ["等级奖励"], [period,lev], all}},
            {day_task_list, cb_fun_lua, handle, {type_get_val, ["每日任务"], [period,goal_id], all}},
            {week_task_list, cb_fun_lua, handle, {type_get_val, ["每周任务"], [period,goal_id], all}},
            {period_task_list, cb_fun_lua, handle, {type_get_val, ["周期任务"], [period,goal_id], all}},
            {advance_card_list, cb_fun_lua, handle, {type_get_val, ["进阶卡配置"], [period,sort_id], all}},
            {price_list, cb_fun_lua, handle, {key_val, ["物价表"], [bid_id], all}}
        ]
        ,sheet = [
            {["常量配置"],[
                #f_column{type = term, name = label, desc = "常量标识", add_list_sign = false,mod = all}
                , #f_column{type = term, name = val, desc = "常量值", add_list_sign = false,mod = all}
                , #f_column{type = bstr, name = desc, desc = "描述", mod = client}
            ]}
            ,{["周期配置"], [
                #f_column{type = int, name = period, desc = "周期", mod = all}
                ,#f_column{type = term, name = start_time, desc = "开启时间", add_list_sign = false, mod = all}
                ,#f_column{type = term, name = end_time, desc = "结束时间", add_list_sign = false, mod = all}
                ,#f_column{type = term, name = open_cond, desc = "开启条件", mod = all}
                ,#f_column{type = int, name = exp_id, desc = "经验物品ID", mod = all}
                ,#f_column{type = int, name = exp_val, desc = "经验物品单价", mod = all}
                ,#f_column{type = int, name = day_exp, desc = "每日经验", mod = all}
                ,#f_column{type = int, name = icon_id, desc = "图标ID", mod = all}
                ,#f_column{type = bstr, name = name, desc = "活动名称", mod = all}
            ]}
            ,{["等级奖励"], [
                #f_column{type = int, name = period, desc = "周期", mod = all}
                ,#f_column{type = int, name = lev, desc = "达到等级", mod = all}
                ,#f_column{type = int, name = exp, desc = "解锁经验", mod = all}
                ,#f_column{type = term, name = reward, desc = "普通奖励", mod = all}
                ,#f_column{type = term, name = rmb_reward, desc = "付费奖励", mod = all}
                ,#f_column{type = int, name = common_price, desc = "普通奖励价值", mod = client}
                ,#f_column{type = int, name = buy_price, desc = "付费奖励价值", mod = client}
                ,#f_column{type = term, name = all_reward, desc = "总显示奖励", mod = client}
                ,#f_column{type = int, name = common_num, desc = "普通奖励数量", mod = client}
                ,#f_column{type = int, name = hight_num, desc = "高级奖励数量", mod = client}
            ]}
            ,{["每日任务"], [
                #f_column{type = int, name = period, desc = "周期", mod = all}
                ,#f_column{type = int, name = goal_id, desc = "目标ID", mod = all}
                ,#f_column{type = kv, kv_type = quest_type, name = quest_type, desc = "任务类型", val = "4", mod = all}
                ,#f_column{type = int, name = day, desc = "开启天数", mod = all}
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
                ,#f_column{type = kv, kv_type = quest_type, name = quest_type, desc = "任务类型", val = "5", mod = all}
                ,#f_column{type = int, name = min_day, desc = "开启天数下限", mod = all}
                ,#f_column{type = int, name = max_day, desc = "开启天数上限", mod = all}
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
            ,{["周期任务"], [
                #f_column{type = int, name = period, desc = "周期", mod = all}
                ,#f_column{type = int, name = goal_id, desc = "目标ID", mod = all}
                ,#f_column{type = kv, kv_type = quest_type, name = quest_type, desc = "任务类型", val = "6", mod = all}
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
                ,#f_column{type = bstr, name = desc1, desc = "描述1", mod = client}
                ,#f_column{type = bstr, name = desc1_1, desc = "描述1_1", mod = client}
                ,#f_column{type = bstr, name = desc2, desc = "描述2", mod = client}
                ,#f_column{type = bstr, name = desc2_1, desc = "描述2_2", mod = client}
                ,#f_column{type = bstr, name = desc3, desc = "描述3", mod = client}
                ,#f_column{type = bstr, name = desc3_1, desc = "描述3_3", mod = client}
                ,#f_column{type = bstr, name = desc4, desc = "描述4", mod = client}
                ,#f_column{type = bstr, name = desc4_1, desc = "描述4_4", mod = client}
                ,#f_column{type = int, name = sort_id, desc = "序号ID", mod = client}
                ,#f_column{type = term, name = award_pic, desc = "图片资源", mod = client}
                ,#f_column{type = term, name = reward_1, desc = "奖励1", mod = all}
                ,#f_column{type = term, name = reward_2, desc = "奖励1", mod = all}
            ]}
            ,{["物价表"], [
                #f_column{type = int, name = sort, desc = "排序", mod = client}
                ,#f_column{type = int, name = bid_id, desc = "物品id", mod = client}
                ,#f_column{type = int, name = price, desc = "单价", mod = client}
            ]}
        ]
    }.
