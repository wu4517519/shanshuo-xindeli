%%----------------------------------------------------
%% 数据配置文件
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(gm_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = gm_data
        ,lua_name = gm_data
        ,desc = "GM配置数据"
        ,source = "gm_data.xml"
        ,target = "gm_data.erl"
        ,inc = []
        ,callback = [
        ]
        ,callback_cli = [
            {list, cb_fun_lua, handle, {key_val, ["CMD"], bid, all}}
        ]
        ,callback_json = [
            {list, cb_fun_json, handle, {key_val, ["CMD"], bid, all}}
        ]
        ,sheet = [
            {["CMD"], [
                    #f_column{type = int, name = bid, desc = "编号", primary = true}
                    ,#f_column{type = bstr, name = tips, desc = "GM命令提示", mod = all}
                    ,#f_column{type = bstr, name = info, desc = "GM命令内容", add_list_sign = false, mod = all}
                    ,#f_column{type = kv, name = is_show, desc = "是否显示", kv_type=bool, mod = all}
                    ,#f_column{type = term, name = list, desc = "包含命令", mod = all}
                ]}
        ]
    }.
