%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2017, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 16. 五月 2017 17:20
%%%-------------------------------------------------------------------
-module(buff_data).


%% API
-export([cfg/0]).

-include("data_config.hrl").
-include("common.hrl").

cfg() ->
    #data_cfg{
        name = buff_data
        ,lua_name = buff_data
        ,desc = "buff配置数据"
        ,source = "buff_data.xml"
        ,target = "buff_data.erl"
        ,inc = ["buff.hrl","common.hrl"]
        ,callback = [
            {get_buff, cb_fun, handle, {get_record, ["BUFF"], bid, buff_data, all}}
        ]
        ,callback_cli = [
            {get_buff_data, cb_fun_lua, handle, {key_val, ["BUFF"], [bid], all}}
        ]
        ,sheet = [
            {["BUFF"], [
                #f_column{type = int, name = bid, desc = "Bid", mod = all}
                ,#f_column{type = bstr, name = name, desc = "名字", mod = all}
                ,#f_column{type = kv, name = type, desc = "类型", mod = all, kv_type = [{"叠加", add},{"覆盖", replace}]}
                ,#f_column{type = kv, name = time_type, desc = "时间类型", mod = server, kv_type = [{"1", system_time}]}
                ,#f_column{type = int, name = group, desc = "组别", mod = all}
                ,#f_column{type = term, name = effect, desc = "效果", mod = all}
                ,#f_column{type = bstr, name = des, desc = "描述", mod = client}
                ,#f_column{type = int, name = icon, desc = "图标", mod = client}
                ,#f_column{type = int, name = seconds, desc = "持续时间", mod = all}

            ]}

        ]
    }.
