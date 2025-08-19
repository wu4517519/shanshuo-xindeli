%%----------------------------------------------------
%% 新春锦鲤
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(holiday_lucky_dog_data).

-export([cfg/0]).

-include("data_config.hrl").
-include("common.hrl").

cfg() ->
    #data_cfg{
        name = holiday_lucky_dog_data
        ,lua_name = holiday_lucky_dog_data
        ,desc = "精英赛配置数据"
        ,source = "holiday_lucky_dog_data.xml"
        ,target = "holiday_lucky_dog_data.erl"
        ,inc = ["common.hrl"]
        ,callback = [
            {{get_constant, "undefined"}, cb_fun, handle, {get_tuple, ["常量配置"], code, val}}
            ,{get_period, cb_fun, handle, {tuple_type, ["data"], camp_id, [period, quest_ids]}}
            ,{get_quest, cb_fun, handle, {get_tuple, ["任务配置"], quest_id, condition}}
            ,{{get_quest_award, "[]"}, cb_fun, handle, {get_tuple, ["奖励配置"], [camp_id, period, lucky_type], award}}
            ,{get_award_info, cb_fun, handle, {tuple_type, ["奖励配置"], [camp_id, period], [lucky_type, limit_num, min_lev, max_lev, limit_charge, limit_counts, limit_number, pro]}}
        ]
        ,callback_cli = [
            {constant, cb_fun_lua, handle, {key_val, ["常量配置"], code, all}},
            {period, cb_fun_lua, handle, {key_val, ["data"], period, [period, quest_ids,open_time]}},
            {quest, cb_fun_lua, handle, {key_val, ["任务配置"], quest_id, all}},
            {quest_award, cb_fun_lua, handle, {type_get_val, ["奖励配置"], [period,lucky_type], [award, limit_number]}}
        ]
        ,callback_json = [
        ]
        ,sheet = [
            {["常量配置"], [
                #f_column{type = atom, name = code, desc = "键", mod = all}
                ,#f_column{type = term, name = val, desc = "值", mod = all,val_cli="{}", add_list_sign = false}
                ,#f_column{type = bstr, name = desc, desc = "描述", mod = client}
            ]}
            ,{["data"],[
                #f_column{type = int, name = camp_id, desc = "活动id", mod = all}
                ,#f_column{type = int, name = period, desc = "周期", mod = all}
                ,#f_column{type = term, name = quest_ids, desc = "任务列表", add_list_sign = false, mod = all}
                ,#f_column{type = bstr, name = open_time, desc = "时间显示", mod = client}
            ]}
            ,{["任务配置"],[
                #f_column{type = int, name = quest_id, desc = "任务id", mod = all}
                ,#f_column{type = term, name = condition, desc = "任务条件", add_list_sign = false, mod = all}
                ,#f_column{type = bstr, name = desc, desc = "任务描述", mod = client}
                ,#f_column{type = int, name = jump_id, desc = "跳转id", mod = client}
            ]}
            ,{["奖励配置"],[
                #f_column{type = int, name = camp_id, desc = "活动id", mod = all}
                ,#f_column{type = int, name = period, desc = "周期", mod = all}
                ,#f_column{type = int, name = lucky_type, desc = "奖励类型", mod = all}
                ,#f_column{type = term, name = award, desc = "奖励内容", mod = all}
                ,#f_column{type = int, name = limit_num, desc = "数量限制", val = "0", mod = all}
                ,#f_column{type = int, name = min_lev, desc = "最低等级限制", val = "0", mod = all}
                ,#f_column{type = int, name = max_lev, desc = "最高等级限制", val = "999", mod = all}
                ,#f_column{type = int, name = limit_charge, desc = "充值数量限制", val = "0", mod = all}
                ,#f_column{type = term, name = limit_counts, desc = "必出次数", val = "[]", mod = all}
                ,#f_column{type = int, name = limit_number, desc = "固定尾数", val = "0", mod = all}
                ,#f_column{type = int, name = pro, desc = "权重", val = "0", mod = all}
            ]}
        ]
    }.
