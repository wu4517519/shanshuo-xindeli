%%----------------------------------------------------
%% 数据配置文件
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(source_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = source_data
        ,lua_name = source_data
        ,desc = "配置数据"
        ,source = "source_data.xml"
        ,target = "source_data.erl"
        ,inc = []
        ,callback = [
            {get, cb_fun, handle, {get_tuple, ["DATA"], id, [evt_type, extend]}}
        ]
        ,callback_cli = [
            {source_data, cb_fun_lua, handle, {key_val, [ "DATA"], [id], all}}
        ],
        callback_json = [
            {source_data, cb_fun_json, handle, {key_val, [ "DATA"], [id], all}}        
        ],
        sheet = [
            {["DATA"], [
                    #f_column{type = int, name = id, desc = "序号", primary = true, mod = all}
                    ,#f_column{type = bstr, name = name, desc = "显示名字", mod = all}
                    ,#f_column{type = bstr, name = desc, desc = "扩展内容描述", mod = all}
                    ,#f_column{type = term, name = lev_limit, desc = "等级限制", mod = all}
                    ,#f_column{type = bstr, name = evt_type, desc = "事件标签", mod = all}
                    ,#f_column{type = term, name = extend, desc = "参数", mod = all}
                    ,#f_column{type = int, name = res_id, desc = "资源id", mod = client}
                    ,#f_column{type = term, name = drops, desc = "掉落展示", mod = client}
                ]}
        ]
    }.
