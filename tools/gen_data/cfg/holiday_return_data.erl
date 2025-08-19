%%----------------------------------------------------
%% 回归活动数据配置文件
%% @author yzq
%%----------------------------------------------------
-module(holiday_return_data).
-export([cfg/0, get/1]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = holiday_return_data
        ,lua_name = holiday_return_data
        ,desc = "回归活动配置数据"
        ,source = "holiday_return_data.xml"
        ,target = "holiday_return_data.erl"
        ,inc = ["common.hrl", "holiday_return.hrl", "quest.hrl"]
        ,callback = [
            {get_const, cb_fun, handle, {get_fun, ["常量配置"], "get_const(~s) -> ~s; %% ~ts", [label,val,desc]}}
            ,{period_list, cb_fun, handle, {tuple_list, ["周期配置"], [period, start_time, end_time, open_cond]}}
            ,{get_holiday_day, cb_fun, handle, {get_tuple, ["周期配置"], period, holiday_day}}
            ,{{get_charge, undefined}, cb_fun, handle, {get_tuple, ["周期配置"], period, [change_id, rewards]}}
            ,{get_buy_info, cb_fun, handle, {get_tuple, ["回归商店"], id, [expend, award]}}
            ,{list, cb_fun, handle, {list, ["回归商店"]}}
            ,{get_limit_info, cb_fun, handle, {get_tuple, ["回归商店"], id, [r_limit_day, r_limit_all]}}
            ,{get, cb_fun, handle, {get_record, ["签到天数配置"], day, new_map, all}}
            , {max_day, cb_fun, handle, {get_max, ["签到天数配置"], day}}
            , {days, cb_fun, handle, {tuple_list, ["签到天数配置"], day}}
            ,{{discount_info, undefined}, cb_fun, handle, {get_tuple, ["超值特惠"], [charge_id, period], [limit_count, reward]}}
            ,{get_quest, cb_fun, handle, {get_record, ["任务数据"], id, holiday_return_feat_data, all}}
            ,{get_quest_by_camp_id, cb_fun, handle, {tuple_type, ["任务数据"], period, id}}
            ,{get_id, cb_fun, handle, {get_tuple, ["任务数据"], [f_id, s_id], id}}
            ,{get_max_day, cb_fun, handle, {get_tuple, ["子活动数据"], camp_id, max_day}}
        ]
        ,callback_cli = [
            {constant, cb_fun_lua, handle, {key_val, ["常量配置"], [label], all}}
            ,{action_holiday, cb_fun_lua, handle, {type_get_val, ["子活动数据"], [period,camp_id], all}}
            ,{privilege, cb_fun_lua, handle, {key_val, ["周期配置"], [period], [rewards,change_id,new_price,old_price]}}
            ,{shop, cb_fun_lua, handle, {key_val, ["回归商店"], [id], all}}
            ,{signin, cb_fun_lua, handle, {key_val, ["签到天数配置"], [day], all}}
            ,{recharge, cb_fun_lua, handle, {type_get_val, ["超值特惠"], [period,charge_id], all}}
            ,{task, cb_fun_lua, handle, {type_get_val, ["任务数据"], [period,id], [id,title,desc,award,source_id]}}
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
                ,#f_column{type = int, name = holiday_day, desc = "活动持续天数", mod = all}
                ,#f_column{type = term, name = rewards, desc = "特权礼包奖励", mod = all}
                ,#f_column{type = int, name = change_id, desc = "充值ID", mod = all}
                ,#f_column{type = int, name = new_price, desc = "现价", mod = client}
                ,#f_column{type = int, name = old_price, desc = "原价", mod = client}
            ]}
            ,{["子活动数据"], [
                #f_column{type = int, name = camp_id, desc = "活动ID", primary = true, mod = all}
                ,#f_column{type = int, name = period, desc = "周期", mod = all}
                ,#f_column{type = kv, name = type, desc = "活动类型", kv_type = {?MODULE, get, [holiday_return_type]}}
                ,#f_column{type = int, name = min_day, desc = "开启天数下限", mod = all}
                ,#f_column{type = int, name = max_day, desc = "开启天数上限", mod = all}
                ,#f_column{type = bstr, name = title, desc = "活动标题", mod = all}
                ,#f_column{type = bstr, name = ico, desc = "活动图标", mod = all}
                ,#f_column{type = int, name = panel_type, desc = "面板类型", mod = client}
                ,#f_column{type = bstr, name = panel_res, desc = "面板资源", mod = all}
            ]}
            ,{["回归商店"], [
                #f_column{type = int, name = id, desc = "id", mod = all}
                ,#f_column{type = term, name = expend, desc = "消耗物品", mod = all}
                ,#f_column{type = term, name = award, desc = "兑换物品", mod = all}
                ,#f_column{type = int, name = r_limit_day, desc = "活动每日每人限兑", mod = all, val = 0}
                ,#f_column{type = int, name = r_limit_all, desc = "活动每人总限兑", mod = all, val = 0}
                ,#f_column{type = bstr, name = title, desc = "标题内容", mod = client}
                ,#f_column{type = kv, name = sub_type, desc = "兑换类型", kv_type = [{"其他",0}, {"每日限兑",1}, {"活动限兑", 2}], mod = client}
            ]}
            ,{["签到天数配置"], [
                #f_column{desc = "天数", type = int, name = day, primary = true, mod = all}
                , #f_column{desc = "名称", type = bstr, name = name, mod = all}
                , #f_column{desc = "奖励", type = term, add_list_sign = false, name = rewards, comment = "[{Id, Num}]", mod = all}
            ]}
            ,{["任务数据"], [
                #f_column{type = int, name = period, desc = "周期", mod = all}
                ,#f_column{type = int, name = id, desc = "任务ID", mod = all}
                ,#f_column{type = int, name = f_id, desc = "父ID", mod = all}
                ,#f_column{type = int, name = s_id, desc = "子ID", mod = all}
                ,#f_column{type = bstr, name = title, desc = "任务标题", mod = client}
                ,#f_column{type = bstr, name = desc, desc = "任务描述", mod = client}
                ,#f_column{type = int, name = ref_day, desc = "N日重置", mod = server}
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
                ,#f_column{type = term, name = award, desc = "奖励内容", mod = all}
                ,#f_column{type = int, name = source_id, desc = "任务跳转id", mod = client}
            ]}
            ,{["超值特惠"], [
                 #f_column{type = int, name = charge_id, desc = "充值ID",mod = all}
                 ,#f_column{type = int, name = period, desc = "周期", mod = all}
                 ,#f_column{type = int, name = val, desc = "直购金额", mod = all}
                , #f_column{type = bstr, name = name, desc = "礼包名称", mod = all}
                 ,#f_column{type = int, name = limit_count, desc = "可购数量", mod = all}
                 ,#f_column{type = term, name = reward, desc = "奖励", mod = all}
             ]}
        ]
    }.

get(holiday_return_type) ->
    [
        {"回归特权",  1}
        ,{"回归签到", 2}
        ,{"回归任务", 3}
        ,{"回归商店", 4}
        ,{"回归特惠", 5}
    ];
get(_) -> [].
