%%----------------------------------------------------
%% 数据配置文件
%% @author
%%----------------------------------------------------
-module(login_days_new_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = login_days_new_data
        ,lua_name = login_days_new_data
        ,desc = "新七日登录配置数据"
        ,source = "login_days_new_data.xml"
        ,target = "login_days_new_data.erl"
        ,inc = []
        ,callback = [
            {get, cb_fun, handle, {get_record, ["天数配置"], day, new_map, all}}
            , {max_day, cb_fun, handle, {get_max, ["天数配置"], day}}
            , {days, cb_fun, handle, {tuple_list, ["天数配置"], day}}
        ]
        ,callback_cli = [
            {day, cb_fun_lua, handle, {key_val, ["天数配置"], [day], all}}
        ]
		,callback_json = [
            {day, cb_fun_json, handle, {key_val, ["天数配置"], [day], all}}
        ]
        ,sheet = [
            {["天数配置"],
             [
              #f_column{desc = "天数", type = int, name = day, primary = true, mod = all}
              , #f_column{desc = "名称", type = bstr, name = name, mod = all}
              , #f_column{desc = "描述", type = bstr, name = desc, width = 360, mod = client}
              , #f_column{desc = "奖励", type = term, add_list_sign = false, name = rewards, comment = "[{Id, Num}]", mod = all}
              , #f_column{desc = "奖励描述", type = bstr, name = reward_desc, width = 200, mod = client}
              , #f_column{desc = "特效动作", type = int, name = action, mod = client}
              , #f_column{desc = "特效位置偏移", type = term, name = pos, mod = client}
              , #f_column{desc = "特殊天数", type = kv, kv_type = bool, name = is_spe_day, val_cli= 1, mod = client}
              , #f_column{desc = "图标资源", type = int, name = icon, mod = client}
              , #f_column{desc = "物品特效", type = term, name = spec_reward, mod = client}
              , #f_column{desc = "本日展示文本", type = bstr, name = day_desc, width = 360, mod = client}
              , #f_column{desc = "明日预告文本", type = bstr, name = next_desc, width = 360, mod = client}
              
             ]}
        ]
    }.
