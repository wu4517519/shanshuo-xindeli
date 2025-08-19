%%----------------------------------------------------
%% "伙伴装备"
%%
%% @author liufenglin 240039421@qq.com
%%----------------------------------------------------
-module(partner_eqm_data).
-author("Administrator").

-include("common.hrl").
-include("data_config.hrl").
%% API
-export([cfg/0]).

cfg() ->
    #data_cfg{
        name = partner_eqm_data
        ,lua_name = partner_eqm_data
        ,desc = "伙伴装备配置数据"
        ,source = "partner_eqm_data.xml"
        ,target = "partner_eqm_data.erl"
        ,inc = ["partner.hrl", "common.hrl", "attr.hrl"]
        ,callback = [
            {{get_addition_attr_score, " 0"}, cb_fun, handle, {get_tuple, ["装备评分"], attr, score}}
            ,{{get_eqm_refine, "undefined"}, cb_fun, handle, {get_tuple, ["装备精炼"], [type, lev], [expend, add, sell]}}
            ,{{get_eqm_set_attr, "[]"}, cb_fun, handle, {get_tuple, ["装备套装"], [id, num], all_attr}}
            ,{get_compound, cb_fun, handle, {get_record, ["装备合成"], id, new_map, all}}
            ,{{get_constant, "undefined"}, cb_fun, handle, {get_tuple, ["常量"], code, val}}
        ]
        ,callback_cli = [
            {partner_const, cb_fun_lua, handle, {key_val, [ "常量"], [code], all}}
            ,{partner_eqm, cb_fun_lua, handle, {val_str, [ "装备精炼"], [type,lev], all}}
            ,{partner_score, cb_fun_lua, handle, {key_val, [ "装备评分"], [attr], all}}
            ,{eqm_compose_id, cb_fun_lua, handle, {type_get_val, [ "装备合成"], [pos_type,pos_id], [id, type, expend,next_id]}}
            ,{eqm_suit, cb_fun_lua, handle, {list_val, [ "装备套装"], [id], all}}
        ]
        ,callback_json = [
            {partner_const, cb_fun_json, handle, {key_val, [ "常量"], [code], all}}
            ,{partner_eqm, cb_fun_json, handle, {key_val, [ "装备精炼"], [type,lev], all}}
            ,{partner_score, cb_fun_json, handle, {key_val, [ "装备评分"], [attr], all}}
            ,{eqm_compose_id, cb_fun_json, handle, {key_val, [ "装备合成"], [id], [id, type, expend]}}
            ,{eqm_suit, cb_fun_json, handle, {list_val, [ "装备套装"], [id], all}}
        ]
        ,sheet = [
            {["常量"], [
                #f_column{type = atom, name = code, desc = "键", mod = all}
                ,#f_column{type = term, name = val, desc = "值", mod = all, add_list_sign = false}
                ,#f_column{type = bstr, name = desc, desc = "描述", mod = all, add_list_sign = false}
            ]}
            ,{["装备精炼"], [
                #f_column{type = kv, kv_type = item_type,  name = type, desc = "部位", mod = all}
                ,#f_column{type = int, name = lev, desc = "精炼等级", mod = all}
                ,#f_column{type = term, name = expend, desc = "精炼消耗", val = "[]", mod = all}
                ,#f_column{type = term, name = add, desc = "精炼属性加成", mod = all}
                ,#f_column{type = term, name = sell, desc = "出售附加", val = "[]", mod = all}
            ]}
            ,{["装备合成"], [
                #f_column{type = int, name = id, desc = "装备id", mod = all}
                ,#f_column{type = kv, kv_type = item_type,  name = type, desc = "部位", mod = all}
                ,#f_column{type = term, name = expend, desc = "合成消耗", val = "[]", mod = all}
                ,#f_column{type = int, name = first_id, desc = "首个合成装备", mod = all}
                ,#f_column{type = int, name = next_id, desc = "下一级合成装备", mod = all}
                ,#f_column{type = int, name = pos_type, desc = "部位类型", mod = client}
                ,#f_column{type = int, name = pos_id, desc = "ID", mod = client}
            ]}
            ,{["装备套装"], [
                #f_column{type = int, name = id, desc = "套装id", mod = all}
                ,#f_column{type = bstr, name = name, desc = "套装名", mod = all}
                ,#f_column{type = int, name = num, desc = "套装数量", mod = all}
                ,#f_column{type = term, name = attr, desc = "套装属性", mod = all}
                ,#f_column{type = term, name = all_attr, desc = "套装总属性", mod = server}
                ,#f_column{type = bstr, name = abb_name, desc = "套装简称", mod = client}
            ]}
            ,{["装备评分"], [
                #f_column{type = atom, name = attr, desc = "属性名", mod = all}
                ,#f_column{type = float, name = score, desc = "评分系数", mod = all}
            ]}
        ]
    }.
