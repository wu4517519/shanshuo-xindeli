%%%-------------------------------------------------------------------
%%% @author panhao
%%% @copyright (C) 2017, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 18. 五月 2017 10:23
%%%-------------------------------------------------------------------
-module(combat_type_data).


%% API
-export([cfg/0]).

-include("data_config.hrl").
-include("common.hrl").

cfg() ->
    #data_cfg{
        name = combat_type_data
        ,lua_name = combat_type_data
        ,desc = "战斗类型配置数据"
        ,source = "combat_type_data.xml"
        ,target = "combat_type_data.erl"
        ,inc = ["common.hrl"]
        ,callback = [
            {{get_const, undefined}, cb_fun, handle, {get_fun, ["常量配置"], "get_const(~ts) -> ~ts; %% ~ts", [key, val, desc]}}
            ,{{can_revive, "true"}, cb_fun, handle, {get_tuple, ["战斗类型"], type, can_revive}}
            ,{get_combat_name, cb_fun, handle, {get_tuple, ["战斗类型"], type, des}}
            ,{{get_max_partner_num, "5"}, cb_fun, handle, {get_tuple, ["战斗类型"], type, max_partner_num}}
            ,{get_revive_count, cb_fun, handle, {get_tuple, ["战斗类型"], type, revive_count}}
            ,{can_add_hp, cb_fun, handle, {get_tuple, ["战斗类型"], type, can_add_hp}}
            ,{{max_time, "0"}, cb_fun, handle, {get_tuple, ["战斗类型"], type, max_time}}
            ,{{get_init_formation, "0"}, cb_fun, handle, {get_tuple, ["战斗类型"], type, init_formation}}
            ,{{get_max_action_count, "999"}, cb_fun, handle, {get_tuple, ["战斗类型"], type, max_action_count}}
            ,{{is_pvp, "0"}, cb_fun, handle, {get_tuple, ["战斗类型"], type, is_pvp}}
            ,{{action_time, "0"}, cb_fun, handle, {get_tuple, ["战斗类型"], type, action_time}}
            ,{{is_use_balance_mode, "0"}, cb_fun, handle, {get_tuple, ["战斗类型"], type, is_use_balance_mode}}
            ,{{get_is_save_partner_log, "0"}, cb_fun, handle, {get_tuple, ["战斗类型"], type, is_save_partner_log}}
            ,{{get_balance_attr, "[]"}, cb_fun, handle, {get_tuple, ["天平模式"], [type, action_count], attr_changed}}
            ,{{get_balance_msg, "<<>>"}, cb_fun, handle, {get_tuple, ["天平模式"], [type, action_count], desc}}
            ,{{need_enter_combat, " true"}, cb_fun, handle, {get_tuple, ["战斗类型"], type, need_enter_combat}}
            ,{{is_skip, " false"}, cb_fun, handle, {get_tuple, ["战斗类型"], type, is_skip}}
            ,{{get_special_par, "[]"}, cb_fun, handle, {get_tuple, ["特殊上阵方案"], id, partners}}
            ,{{per_speed, " 0"}, cb_fun, handle, {get_tuple, ["战斗类型"], type, per_speed}}
            ,{get_combat_speed, cb_fun, handle, {get_tuple, ["战斗倍速"], speed, [limit_lev, limit_vip_lev]}}
        ]
        ,callback_cli = [
             {fight_list, cb_fun_lua, handle, {key_val, [ "战斗类型"], [type], all}}
             ,{blance_fight_mode, cb_fun_lua, handle, {type_val, ["天平模式"], [type,action_count], all}}
            ,{const, cb_fun_lua, handle, {key_val, ["常量配置"], [key], all}}
            ,{combat_speed, cb_fun_lua, handle, {key_val, ["战斗倍速"], [speed], all}}
        ]
        ,callback_json = [
             {fight_list, cb_fun_json, handle, {key_val, [ "战斗类型"], [type], all}}
             ,{blance_fight_mode, cb_fun_json, handle, {type_val, ["天平模式"], [type,action_count], all}}
            ,{const, cb_fun_json, handle, {key_val, ["常量配置"], [key], all}}
            ,{combat_speed, cb_fun_json, handle, {key_val, ["战斗倍速"], [speed], all}}
        ]
        ,sheet = [
            {["常量配置"], [
                    #f_column{type = atom, name = key, desc = "键", primary = true, mod = all}
                    ,#f_column{type = term, name = val, desc = "值", add_list_sign=false, mod = all}
                    ,#f_column{type = str, name = desc, desc = "描述", mod = all}
            ]}
            ,{["战斗类型"], [
                #f_column{type = int, name = type, desc = "ID", mod = all}
                ,#f_column{type = bstr, name = des, desc = "说明", mod = all}
                ,#f_column{type = kv, name = can_revive, desc = "是否可以复活", mod = all, kv_type = [{"是", true},{"否", false}]}
                ,#f_column{type = int, name = max_partner_num, desc = "上阵伙伴的最大个数", mod = all}
                ,#f_column{type = int, name = revive_count, desc = "可复活次数", mod = all}
                ,#f_column{type = kv, name = can_add_hp, desc = "是否可以加血", mod = all, kv_type = [{"是", true},{"否", false}]}
                ,#f_column{type = int, name = max_time, desc = "最大战斗时间", mod = all}
                ,#f_column{type = int, name = init_formation, desc = "首次默认上阵方案", mod = server}
                ,#f_column{type = int, name = max_action_count, desc = "己方行动X回合结算", mod = all}
                ,#f_column{type = int, name = is_pvp, desc = "是否PVP", mod = all}
                ,#f_column{type = int, name = action_time, desc = "出招时间", mod = all}
                ,#f_column{type = int, name = is_use_balance_mode, desc = "是否启用天平模式", mod = all}
                ,#f_column{type = kv, name = need_enter_combat, desc = "是否进入战斗", kv_type = [{"是", true},{"否", false}], mod = all}
                ,#f_column{type = kv, name = is_skip, desc = "是否跳过战斗", kv_type = [{"是", true},{"否", false}], mod = all}
                ,#f_column{type = bstr, name = start_effect, desc = "开场特效", mod = all}
                ,#f_column{type = int, name = per_speed, desc = "百分比乱敏", mod = all}
                ,#f_column{type = int, name = is_save_partner_log, desc = "是否存伙伴战斗日志", val = "0", mod = server}
                ,#f_column{type = int, name = is_guild_pvp, desc = "公会pvp", mod = all}
                ,#f_column{type = term, name = from, desc = "布阵类型", mod = client}

            ]}
            ,{["天平模式"], [
                #f_column{type = int, name = type, desc = "类型", mod = all}
                ,#f_column{type = int, name = action_count, desc = "总行动次数", mod = all}
                ,#f_column{type = term, name = attr_changed, desc = "属性变化", mod = server}
                ,#f_column{type = bstr, name = desc, desc = "提示描述", mod = client}
            ]}
            ,{["特殊上阵方案"], [
                #f_column{type = int, name = id, desc = "方案ID", mod = server}
                ,#f_column{type = term, name = partners, desc = "伙伴ID", mod = server}
            ]}
            ,{["战斗倍速"], [
                #f_column{type = int, name = speed, desc = "速度", mod = all}
                ,#f_column{type = int, name = limit_lev, desc = "等级", val = "1", mod = all}
                ,#f_column{type = int, name = limit_vip_lev, desc = "VIP等级", val = "0", mod = all}
            ]}
        ]
    }.
