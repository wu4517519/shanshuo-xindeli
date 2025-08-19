%%----------------------------------------------------
%% 数据配置文件
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(charge_oppo_acc_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = charge_oppo_acc_data
        ,lua_name = charge_oppo_acc_data
        ,js_name = charge_oppo_acc_data
        ,desc = "配置数据"
        ,source = "charge_oppo_acc_data.xml"
        ,target = "charge_oppo_acc_data.erl"
        ,splitv = 1
        ,head_rows = 2
        ,inc = []
        ,callback = [
            {{get, undefined}, cb_fun, handle, {get_tuple, ["DATA"], new_acc, old_acc}}
        ]
        ,callback_cli = [
        ]
        ,sheet = [
            {["DATA"], [
                    #f_column{type = bstr, name = old_acc, desc = "旧账号", primary = true, mod = all}
                    ,#f_column{type = bstr, name = new_acc, desc = "新账号", add_list_sign=false, mod = all}
                ]}
        ]
    }.
