%%----------------------------------------------------
%% 数据配置文件
%% @author whjing2011@gmail.com
%%----------------------------------------------------
-module(city_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = city_data
        ,lua_name = city_data
        ,desc = "城市配置数据"
        ,source = "city_data.xml"
        ,target = "city_data.erl"
        ,inc = ["common.hrl", "city.hrl"]
        ,callback = [
            {activate_cond, cb_fun, handle, {get_tuple, ["建筑"], id, activate}}
        ]
        ,callback_cli = [
            {base, cb_fun_lua, handle, {key_val, ["建筑"], id, [name, activate, desc, is_verifyios]}}
            ,{const, cb_fun_lua, handle, {key_val, ["常量"], code, [val, desc]}}
        ]
        ,callback_json = [
            {base, cb_fun_json, handle, {key_val, ["建筑"], id, [name, activate, desc, is_verifyios]}}
        ]

        ,sheet = [
            {["建筑"], [
                    #f_column{type = int, name = id, desc = "ID", primary = true, comment = "1-255", mod = all}
                    ,#f_column{type = bstr, name = name, desc = "名称", mod = all}
                    ,#f_column{type = term, name = activate, desc = "激活条件", mod = all}
                    ,#f_column{type = bstr, name = desc, desc = "详情描述", mod = client}
                    ,#f_column{type = kv, name = is_verifyios, desc = "审核服是否显示", kv_type = [{"是", 1}, {"否", 0}], val_cli = 1, mod = client}
                ]},


            {["常量"], [
                #f_column{type = atom, name = code, desc = "标签", mod = all}
                ,#f_column{type = term, name = val, desc = "值", mod = all,val_cli="{}", add_list_sign = false}
                ,#f_column{type = bstr, name = desc, desc = "描述", mod = client}
            ]}

        ]
    }.
