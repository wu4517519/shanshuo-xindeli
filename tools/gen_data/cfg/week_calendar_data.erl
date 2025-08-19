%%----------------------------------------------------
%% 数据配置文件
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(week_calendar_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = week_calendar_data
        ,lua_name = week_calendar_data
        ,desc = "配置数据"
        ,source = "week_calendar_data.xml"
        ,target = "week_calendar_data.erl"
        ,inc = []
        ,callback = [
        ]
        ,callback_cli = [
            {week_calendar, cb_fun_lua, handle, {type_val, ["周历"], [week], all}}
            ,{all_time, cb_fun_lua, handle, {key_val, ["全部时间段"], [seq], all}}
        ]
        ,sheet = [
            {["周历"], [
                    #f_column{type = int, name = week, desc = "星期几", mod = all}
                    ,#f_column{type = int, name = seq, desc = "序号", mod = all}
                    ,#f_column{type = bstr, name = hour_minute, desc = "时分", mod = all}
                    ,#f_column{type = int, name = id, desc = "编号", mod = all}
                    ,#f_column{type = bstr, name = desc, desc = "描述", mod = all}
                ]}
            ,{["全部时间段"], [
                    #f_column{type = int, name = seq, desc = "序号", primary = true, mod = all}
                    ,#f_column{type = bstr, name = hour_minute, desc = "时分", mod = all}
                ]}
        ]
    }.
