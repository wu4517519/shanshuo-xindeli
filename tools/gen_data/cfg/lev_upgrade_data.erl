
%%----------------------------------------------------
%% 数据配置文件
%% @author 
%%----------------------------------------------------
-module(lev_upgrade_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = lev_upgrade_data
        ,lua_name = lev_upgrade_data
        ,desc = "配置数据"
        ,source = "lev_upgrade_data.xml"
        ,target = "lev_upgrade_data.erl"
        ,inc = []
        ,callback = [
        ]
        ,callback_cli = [
            {info, cb_fun_lua, handle, {type_val, ["DATA"], [lev], all}}
        ]
        ,sheet = [
            {["DATA"], [
                    #f_column{type = int, name = lev, desc = "等级", mod = client}
                    ,#f_column{type = bstr, name = title, desc = "条目名称", mod = client}
                    ,#f_column{type = bstr, name = desc, desc = "条目描述", mod = client}
                    ,#f_column{type = bstr, name = status_desc, desc = "条目状态描述", mod = client}
                    ,#f_column{type = int, name = status, desc = "是否开启", mod = client}
                    ,#f_column{type = bstr, name = res_id, desc = "资源", mod = client}
                ]}
        ]
    }.
