
%%----------------------------------------------------
%% 数据配置文件
%% @author 
%%----------------------------------------------------
-module(item_product_data).
-export([cfg/0]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = item_product_data
        ,lua_name = item_product_data
        ,desc = "配置数据"
        ,source = "item_product_data.xml"
        ,target = "item_product_data.erl"
        ,inc = []
        ,callback = [
            {get, cb_fun, handle, {get_record, ["DATA"], bid, new_map, all}}
        ]
        ,callback_cli = [
             {product_const, cb_fun_lua, handle, {key_val, [ "常量"], code, all}}
             ,{product_data, cb_fun_lua, handle, {key_val, [ "DATA"], [bid], all}}
        ]
		,callback_json = [
             {product_const, cb_fun_json, handle, {key_val, [ "常量"], code, all}}
             ,{product_data, cb_fun_json, handle, {key_val, [ "DATA"], [bid], all}}
        ]
        ,sheet = [
            {["DATA"], [
                    #f_column{type = int, name = bid, desc = "物品ID", mod = all}
                    ,#f_column{type = bstr, name = name, desc = "物品名称", mod = all}
                    ,#f_column{type = int, name = lev, desc = "等级限制", mod = all}
                    ,#f_column{type = term, name = need_items, desc = "合成材料", mod = all}
                    ,#f_column{type = term, name = loss, desc = "资产消耗", val = "[]", mod = all}
                    ,#f_column{type = int, name = order, desc = "排序", mod = client}
                ]}
            ,{["常量"], [
                #f_column{type = atom, name = code, desc = "标签", mod = all}
                ,#f_column{type = term,name = val, desc = "值", mod = client}
                ,#f_column{type = bstr, name = desc, desc = "描述", mod = all}
            ]}
        ]
    }.
