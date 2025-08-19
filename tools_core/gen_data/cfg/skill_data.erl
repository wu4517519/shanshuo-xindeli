%%%-------------------------------------------------------------------
%%% @author Administrator
%%% @copyright (C) 2016, <COMPANY>
%%% @doc
%%%
%%% @end
%%% Created : 22. 十二月 2016 8:48
%%%-------------------------------------------------------------------
-module(skill_data).
-export([cfg/0]).

-export([skill_type/0, target_type/0, effect_type/0, hit_type/0, trigger_condition/0, join_type/0, buff_result_type/0
        ,positive_or_negative_type/0, effect_condition/0, passive_effect_condition/0, skill_target/0, hurt_type/0, skill_best_target/0, fit_combat_type/0
]).
-include("data_config.hrl").
-include("common.hrl").
cfg() ->
    #data_cfg{
        name = skill_data
        ,lua_name = skill_data
        ,desc = "skill配置数据"
        ,source = "skill_data.xml"
        ,target = "skill_data.erl"
        ,inc = ["skill.hrl", "common.hrl"]
        ,callback = [
            {list_ids, cb_fun, handle, {list, ["技能_1", "技能_2", "技能_3", "技能_4"]}}
            ,{get_skill, cb_fun, handle, {get_record, ["技能_1", "技能_2", "技能_3", "技能_4"], bid, skill_data, all}}
            ,{get_effect, cb_fun, handle, {get_record, ["效果_1", "效果_2", "效果_3", "效果_4"], bid, effect_data, all}}
            ,{get_buff, cb_fun, handle, {get_record, ["BUFF"], bid, combat_buff_data, all}}
            ,{get_buff_pro, cb_fun, handle, {get_tuple, ["BUFF"], bid, group_pro}}
            ,{{get_skill_id_by_group, 2, "get_skill_id_by_group(_Id, _Lev) -> undefined."}, cb_fun, handle, {get_fun, ["技能_1", "技能_2", "技能_3", "技能_4"], "get_skill_id_by_group(~s, ~s) -> ~s;", [group, level, bid]}}
        ]
        ,callback_cli = [
            {skill_data1, [
                {get_effect, cb_fun_lua, handle, {val_str, ["效果_1"], [bid], all}}
                ,{get_skill, cb_fun_lua, handle, {val_str, ["技能_1"], [bid], all}}
            ]}
            ,{skill_data2, [
                {get_effect, cb_fun_lua, handle, {val_str, ["效果_2"], [bid], all}}
                ,{get_skill, cb_fun_lua, handle, {val_str, ["技能_2"], [bid], all}}
            ]}
            ,{skill_data3, [
                {get_effect, cb_fun_lua, handle, {val_str, ["效果_3"], [bid], all}}
                ,{get_skill, cb_fun_lua, handle, {val_str, ["技能_3"], [bid], all}}
            ]}
            ,{skill_data4, [
                {get_effect, cb_fun_lua, handle, {val_str, ["效果_4"], [bid], all}}
                ,{get_skill, cb_fun_lua, handle, {val_str, ["技能_4"], [bid], all}}
            ]}
            ,{get_act_data, cb_fun_lua, handle, {key_val, ["动作"], [bid], all}}
            ,{get_effect_data, cb_fun_lua, handle, {key_val, ["特效"], [bid], all}}
            ,{get_buff, cb_fun_lua, handle, {key_val, ["BUFF"], [bid], all}}
            ,{get_skill_group, cb_fun_lua, handle, {type_val, ["技能_1", "技能_2", "技能_3"], [group], bid}}
            ,{get_shake_data, cb_fun_lua, handle, {key_val, ["震屏"], [bid], all}}
            ,{get_model_data, cb_fun_lua, handle, {key_val, ["特殊模型偏移"], [bid], all}}
        ]
        ,callback_json = [
            {get_effect, cb_fun_json, handle, {val, ["效果_1", "效果_2", "效果_3"], [bid], all}}
            ,{get_skill, cb_fun_json, handle, {val, ["技能_1", "技能_2", "技能_3"], [bid], all}}
            ,{get_act_data, cb_fun_json, handle, {key_val, ["动作"], [bid], all}}
            ,{get_effect_data, cb_fun_json, handle, {key_val, ["特效"], [bid], all}}
            ,{get_buff, cb_fun_json, handle, {key_val, ["BUFF"], [bid], all}}
            ,{get_skill_group, cb_fun_json, handle, {type_val, ["技能_1", "技能_2", "技能_3"], [group], bid}}
            ,{get_shake_data, cb_fun_json, handle, {key_val, ["震屏"], [bid], all}}
            ,{get_model_data, cb_fun_json, handle, {key_val, ["特殊模型偏移"], [bid], all}}
        ]
        ,sheet = [
            {["技能_1", "技能_2", "技能_3", "技能_4"], [
                #f_column{type = int, name = bid, desc = "Bid", mod = all, primary = true}
                ,#f_column{type = bstr, name = name, desc = "名字", mod = all}
                ,#f_column{type = bstr, name = owner, desc = "归属英雄", mod = all}
                ,#f_column{type = int, name = group, desc = "技能组", mod = all, primary = true}
                ,#f_column{type = int, name = next_id, desc = "下级技能", mod = all}
                ,#f_column{type = int, name = min_play_time, desc = "最短时间", mod = server}
                ,#f_column{type = int, name = level, desc = "技能等级", mod = all, primary = true}
                ,#f_column{type = int, name = is_normal_skill, desc = "普通攻击", mod = all}
                ,#f_column{type = int, name = cd, desc = "cd时间", mod = all}
                ,#f_column{type = kv, name = type, desc = "类型", kv_type = {?MODULE, skill_type, []}, mod = all}
                ,#f_column{type = int, name = is_combat_hidden, desc = "战斗隐藏", mod = server}
                ,#f_column{type = kv, name = fit_combat_type, desc = "适用场合", kv_type = {?MODULE, fit_combat_type, []}, mod = all}
                ,#f_column{type = kv, name = best_target, desc = "优先目标", kv_type = {?MODULE, skill_best_target, []}, mod = all}
                ,#f_column{type = kv, name = trigger_condition, desc = "被动触发条件", kv_type = {?MODULE, trigger_condition, []}, mod = server}
                ,#f_column{type = term, name = trigger_param, desc = "被动触发参数", add_list_sign=false, mod = server}
                ,#f_column{type = kv, name = target, desc = "可选目标", kv_type = {?MODULE, skill_target, []},mod = all}
                ,#f_column{type = int, name = count, is_null = false, desc = "打击次数", mod = all}
                ,#f_column{type = term, name = effect_list, desc = "效果", mod = all}
                ,#f_column{type = term, name = add_attr, desc = "被动加属性", mod = all}
                ,#f_column{type = term, name = skill_changed, desc = "技能转换", mod = server}
                ,#f_column{type = int, name = hallows_atk, desc = "神器技能伤害", mod = client}
                ,#f_column{type = bstr, name = des, desc = "描述", mod = client}
                ,#f_column{type = bstr, name = open_desc, desc = "技能开启描述", mod = client}
                ,#f_column{type = bstr, name = skill_desc, desc = "技能升级描述", mod = client}
                ,#f_column{type = bstr, name = icon, desc = "图标", mod = client}
                ,#f_column{type = kv, name = is_play_sound, desc = "是否播放音效", kv_type = [{"是", 1}, {"否", 0}], mod = client}
                ,#f_column{type = int, name = skill_type, desc = "技能偏向", mod = client}
                ,#f_column{type = int, name = passive_skill_show, desc = "被动技能是否飘字",val_cli = 1 ,mod = client}
                ,#f_column{type = term, name = buff_des, desc = "BUFF描述", mod = client}
                ,#f_column{type = int, name = power, desc = "技能战力", mod = all}
                ,#f_column{type = int, name = priority, min = -100, desc = "优先出手", mod = server}
                ,#f_column{type = int, name = target_multi, desc = "单体群体",val_cli = 0, mod = client}
                ,#f_column{type = int, name = fire_cd, desc = "释放回合",val_cli = 0, mod = client}
                ,#f_column{type = int, name = client_lev, desc = "客户端等级",val_cli = 0, mod = client}
                
            ]}
            , {["效果_1", "效果_2", "效果_3", "效果_4"], [
                #f_column{type = int, name = bid, desc = "Bid", mod = all, primary = true}
                ,#f_column{type = int, name = group, desc = "技能组", mod = all}
                ,#f_column{type = kv, name = target_type, desc = "目标类型", kv_type = {?MODULE, target_type, []}, mod = all}
                ,#f_column{type = int, name = target_num, desc = "目标数量", mod = server}
                ,#f_column{type = kv, name = condition, desc = "生效条件", kv_type = {?MODULE, effect_condition, []}, mod = server}
                ,#f_column{type = kv, name = passive_effect, desc = "被动触发条件", kv_type = {?MODULE, passive_effect_condition,[]}, mod = server}
                ,#f_column{type = atom, name = condition_param, desc = "生效条件参数", mod = server}
                ,#f_column{type = kv, name = effect_type, desc = "效果类型", kv_type = {?MODULE, effect_type, []}, mod = all}
                ,#f_column{type = kv, name = hurt_type, desc = "伤害类型", kv_type = {?MODULE, hurt_type, []}, mod = server}
                ,#f_column{type = term, name = effect_param, desc = "效果参数", mod = server}
                ,#f_column{type = int, name = base_hit, desc = "原始命中率", mod = server}
                ,#f_column{type = term, name = extra_param, desc = "拓展参数", mod = server}
                ,#f_column{type = kv, name = hit_type, desc = "命中类型", kv_type = {?MODULE, hit_type, []}, mod = server}
                ,#f_column{type = term, name = action_list, desc = "动作组", mod = client}
                ,#f_column{type = bstr, name = anime_res,  desc= "攻击资源", mod = client}
                ,#f_column{type = bstr, name = anime_user_atk,  desc= "攻击动作", mod = client}
                ,#f_column{type = term, name = bact_effect_list, desc = "施法特效", mod = client}
                ,#f_column{type = term, name = act_effect_list, desc = "出手点特效", mod = client}
                ,#f_column{type = term, name = area_effect_list, desc = "范围特效", mod = client}
                ,#f_column{type = term, name = hit_effect_list, desc = "受击点特效", mod = client}
                ,#f_column{type = term, name = hurt_effect_list, desc = "打击特效", mod = client}
                ,#f_column{type = term, name = trc_effect_list, desc = "弹道特效", mod = client}
                ,#f_column{type = int, name = shake_id, desc = "震屏", mod = client}
                ,#f_column{type = bstr, name = ready_sound, desc = "施法音效", mod = client}
                ,#f_column{type = bstr, name = attack_sound, desc = "出手音效", mod = client}
                ,#f_column{type = bstr, name = hit_sound, desc = "受击音效", mod = client}
                ,#f_column{type = kv, name = is_play_hit_sound, desc = "是否播放受击音效", kv_type = [{"是", 1}, {"否", 0}], mod = client}
                ,#f_column{type = bstr, name = effect_desc, desc = "效果描述", mod = all}
                ,#f_column{type = bstr, name = hit_action,val_cli = "hurt",desc = "受击动作", mod = client}
                ,#f_column{type = int, name = act_hurt_type,val_cli = 0 ,desc = "受击表现", mod = client} 
                ,#f_column{type = int, name = is_move_map,val_cli = 0 ,desc = "是否位移", mod = client} 
                ,#f_column{type = int, name = is_must_die,val_cli = 0 ,desc = "死亡移除", mod = client}
                ,#f_column{type = bstr, name = shout_trick,desc = "播放喊招音效", mod = client}
                ,#f_column{type = int, name = split_hurt,val_cli = 1 ,desc = "拆分伤害次数", mod = client}
                ,#f_column{type = int, name = play_stand,val_cli = 1 ,desc = "是否收招", mod = client}
                
            ]}
            , {["BUFF"], [
                #f_column{type = int, name = bid, desc = "Bid", mod = all, primary = true}
                ,#f_column{type = bstr, name = name, desc = "名称", mod = all}
                ,#f_column{type = int, name = group, desc = "组别", mod = all}
                ,#f_column{type = kv, name = join_type, desc = "叠加类型", kv_type = {?MODULE, join_type, []}, mod = all}
                ,#f_column{type = int, name = lev, desc = "效果等级", mod = server}
                ,#f_column{type = int, name = join_num, desc = "叠加数量", mod = server}
                ,#f_column{type = int, name = duration , desc = "持续时间", mod = all}
                ,#f_column{type = kv, name = buff_result_type, desc = "效果类型", kv_type = {?MODULE, buff_result_type, []}, mod = server}
                ,#f_column{type = kv, name = clean_when_dead, desc = "死亡清除", mod = all, kv_type = [{"是",true},{"否",false}]}
                ,#f_column{type = int, name = clean_next_wave, desc = "持续波数", mod = server}
                ,#f_column{type = int, name = probability, desc = "生效概率", mod = server}
                ,#f_column{type = term, name = buff_result, desc = "参数", mod = server}
                ,#f_column{type = kv, name = positive_or_negative , desc = "增益或减益buff", kv_type = {?MODULE, positive_or_negative_type, []},mod = all}
                ,#f_column{type = kv, name = can_reduce, desc = "能否驱散", kv_type = [{"是", can_reduce}, {"否", can_not_reduce}], mod = server}
                ,#f_column{type = bstr, name = desc, desc = "描述", mod = all}
                ,#f_column{type = int, name = icon, desc = "图标", mod = client}
                ,#f_column{type = int, name = res, desc = "特效", mod = client}
                ,#f_column{type = bstr, name = client_desc, desc = "飘字", mod = client}
                ,#f_column{type = int, name = efftive_effect, desc = "生效特效", mod = client}
                ,#f_column{type = kv, name = can_select, desc = "是否可选技能", val_cli= 1,kv_type = [{"是", 1}, {"否", 0}], mod = client}
                ,#f_column{type = int, name = per , desc = "百分比", mod = client}
                ,#f_column{type = kv, name = is_passive, rec_name = is_show, desc = "buff表现", kv_type = [{"是", true, 1}, {"否", false, 0}], mod = all}
                ,#f_column{type = bstr, name = buff_spine, desc = "变身模型ID", mod = client}
                ,#f_column{type = kv, name = is_release, desc = "是否移除",val_cli= 1,kv_type = [{"是", 1}, {"否", 0}],mod = client}
                ,#f_column{type = int, name = group_pro, desc = "buff组内权重", mod = all}
                ,#f_column{type = int, name = dot_type, desc = "持续伤害类型", comment = "0:非持续伤害 1:中毒 2:流血  3:灼烧", val = "0", mod = server}
            ]}
            ,{["动作"], [
                #f_column{type = int, name = bid, desc = "Bid", mod = client}
                ,#f_column{type = bstr, name = name, desc = "说明", mod = client}
                ,#f_column{type = int, name = act_type, desc = "动作类型", mod = client}
                ,#f_column{type = term, name = act_args, desc = "动作参数", mod = client}
            ]}
             ,{["特效"], [
                #f_column{type = int, name = bid, desc = "特效ID", mod = client, primary = true}
                ,#f_column{type = int, min = -9999, name = x_fix, desc = "X轴偏移", mod = client}
                ,#f_column{type = int, min = -9999, name = y_fix, desc = "Y轴偏移", mod = client}
                ,#f_column{type = int, name = scale, desc = "缩放", mod = client}
                ,#f_column{type = int, name = h_scale, desc = "水平翻转", mod = client}
                ,#f_column{type = kv, name = play_type, desc = "播放位置", kv_type = [{"角色", 1}, {"场景", 2}, {"友方", 3}, {"敌方", 4},{"目标", 5}], mod = client}
                ,#f_column{type = bstr, name = res_up, desc = "上层资源", mod = client}
                ,#f_column{type = bstr, name = res_down, desc = "下层资源", mod = client}
                ,#f_column{type = bstr, name = spec_res_up, desc = "友方资源", mod = client}
                ,#f_column{type = bstr, name = up_action_name, desc = "上层动作名称", mod = client}
                ,#f_column{type = bstr, name = down_action_name, desc = "下层层动作名称", mod = client}
                ,#f_column{type = kv, name = is_fornt, desc = "是否后置",val_cli = 0 ,kv_type = [{"否", 0}, {"是", 1}], mod = client}
                ,#f_column{type = kv, name = is_col_effect, desc = "是否列特效",val_cli = 0,kv_type = [{"否", 0}, {"是", 1}],mod = client}
            ]}
            ,{["震屏"], [
                #f_column{type = int, name = bid, desc = "震屏ID", mod = client, primary = true}
                ,#f_column{type = int, min = 0, name = shake_strength, desc = "幅度", mod = client}
                ,#f_column{type = int, min = 0, name = shake_rate, desc = "震动时间间隔", mod = client}
                ,#f_column{type = int, min = 0, name = shake_time, desc = "震动次数", mod = client}
            ]}
            ,{["特殊模型偏移"], [
                #f_column{type = bstr, name = bid, desc = "资源ID", mod = client}
                ,#f_column{type = int, min = -999, name = model_height, desc = "模型高度", mod = client}
            ]}
            
        ]
    }.




skill_type() ->
    [
        {"主动",active_skill,"active_skill"}
        ,{"被动", passive_skill,"passive_skill"}
        ,{"装备被动", eqm_passive_skill,"eqm_passive_skill"}
    ].

target_type() ->
    [
        {"敌方", enemy_and_random, 1}    %% 一个或多个敌方
        ,{"友方", ally_and_random, 2}    %% 一个或多个友方
        ,{"继承目标", last_target, 3}    %% 上个效果的目标
        ,{"自己", self, 4}           %% 打自己
        ,{"死亡切换", enemy_to_die, 5}   %% 这个技能是一个一个的打死，目标数量为1
        ,{"全单位随机", all_random, 6}   %% 所有单位随机
        ,{"友方血最少", ally_minimal_hp, 7}   %% 友方血量最少的
        ,{"敌方血最少", enemy_minimal_hp, 8}   %% 敌方血量最少的
        ,{"切换敌方目标", switch_enemy, 9}
        ,{"选中的敌方目标", enemy_of_skill_target, 10}
        ,{"被暴击目标", targets_be_crit, 11}
        ,{"友方死亡", dead_ally, 12}
        ,{"全场除自己", alive_except_self, 13}
        ,{"友方血上限最多", ally_maximum_hp_max, 14}
        ,{"除了自己的友方", ally_except_self, 15}
        ,{"非己最少血量受击目标",min_hp_except_self_in_last, 16}
        ,{"非选中的敌方目标", enemy_except_skill_target, 17}
        ,{"非选中的敌方目标", enemy_except_skill_target, 18}
        ,{"灼烧敌方目标", enemy_firing_target, 19}
        ,{"不重复敌方目标", enemy_norepeat_target, 20}
        ,{"友方血最大", max_hp_per_ally, 21}   
        ,{"敌方血最大", max_hp_per_enemy, 22}   
        ,{"优先前排", enemy_front_row, 23}
        ,{"优先中排", enemy_middle_row, 24}
        ,{"优先后排", enemy_back_row, 25}
        ,{"对面一行", enemy_face_col, 26}
        ,{"优先前中排", enemy_1_2_row, 27}
        ,{"优先前排补足", enemy_front_row_acc, 28}
        ,{"优先中排补足", enemy_middle_row_acc, 29}
        ,{"优先后排补足", enemy_back_row_acc, 30}
        ,{"对面一行补足", enemy_face_col_acc, 31}
        ,{"优先前中排补足", enemy_1_2_row_acc, 32}
        ,{"己方优先前排", ally_front_row, 33}
        ,{"己方优先中排", ally_middle_row, 34}
        ,{"己方优先后排", ally_back_row, 35}
        ,{"己方对面一行", ally_face_col, 36}
        ,{"己方优先前中排", ally_1_2_row, 37}
        ,{"己方优先前排补足", ally_front_row_acc, 38}
        ,{"己方优先中排补足", ally_middle_row_acc, 39}
        ,{"己方优先后排补足", ally_back_row_acc, 40}
        ,{"己方对面一行补足", ally_face_col_acc, 41}
        ,{"己方优先前中排补足", ally_1_2_row_acc, 42}
        ,{"默认攻击", enemy_default, 43}
        ,{"攻击方", attack, 44}
        ,{"技能选目标", skill, 45}
        ,{"优先中后排补足", enemy_2_3_row_acc, 46}
        ,{"己方有减益BUFF", ally_negative_buff_target, 47}
        ,{"对面人数最多的一行", enemy_face_col_max_num, 48}
        ,{"优先未选中", not_selected, 49}
        ,{"优先可盗取", buff_can_fetch, 50}
        ,{"友方攻击最高", max_atk_ally, 51}
        ,{"优先中后排攻击顺序补足", enemy_2_3_row_acc_with_atk, 52}
        ,{"优先后排攻击顺序补足", enemy_back_row_acc_with_atk, 53}
        ,{"优先后排血量顺序补足", enemy_back_row_acc_with_hp_per, 54}
        ,{"除了自己优先后排血量顺序补足", enemy_back_row_acc_with_hp_per_exit_self, 55}
        ,{"优先无免疫后排补足", enemy_back_row_acc_with_no_immune, 56} %% @todo 这里条件判断无免疫时 写死了无免疫类型是2 后续复用要留意 lfl-2019-12-23
        ,{"活着的敌方优先复仇目标", enemy_and_random_by_revanche_buff, 57}
        ,{"默认敌方优先复仇目标", enemy_default_by_revanche_buff, 58}
        ,{"血量最低优先复仇目标", enemy_minimal_hp_by_revanche_buff, 59}
        ,{"非前效果目标", enemy_except_ago_effect_target, 60}
        ,{"中后排补足优先复仇目标", enemy_2_3_row_acc_by_revanche_buff, 61}
        ,{"继承伤害目标", last_hurt_target, 62}    %% 上个伤害效果的目标
        ,{"累计伤害目标", acc_hurt_target, 63}    %% 累计技能伤害效果的目标
        ,{"继承目标_可选数量", last_target_select_num, 64}    %% 上个效果的目标
        ,{"优先控制和负面状态友方", ally_buff_target, 65}
        ,{"友方随机", ally_random, 66}    %% 一个或多个友方
        ,{"累计前次伤害目标", acc_once_hurt_target, 67}    %% 累计前次伤害目标的目标

    ].

skill_target() ->
    [
        {"敌方存活单位", alive_enemy, 1}
        ,{"友方存活单位", alive_ally, 2}
        ,{"友方死亡单位", dead_ally, 3}
        ,{"敌方死亡单位", dead_enemy, 4}
        ,{"自己", self, 5}
        ,{"全场除自己", alive_except_self, 6}
        ,{"友方存活单位除了自己", alive_ally_except_self, 7}

    ].

skill_best_target() ->
    [
        {"血量比例最小", min_hp_per}
        ,{"血量比例最大", max_hp_per}
        ,{"速度最低", min_speed}
        ,{"速度最高", max_speed}
        ,{"攻击最低", min_atk}
        ,{"攻击最高", max_atk}
        ,{"物防最低", min_def_p}
        ,{"物防最高", max_def_p}
        ,{"法防最低", min_def_s}
        ,{"法防最高", max_def_s}
        ,{"防御最低", min_def}
        ,{"防御最高", max_def}
        ,{"优先BOSS", boss}
        ,{"攻击条最低", min_distance}
        ,{"攻击条最高", max_distance}
        ,{"破甲", has_reduce_def}
        ,{"优先坦克目标", career_type1}
        ,{"优先物攻目标", career_type2}
        ,{"优先法师目标", career_type3}
        ,{"优先辅助目标", career_type4}
    ].

effect_type() ->
    [
        {"伤害", hurt,1}
        ,{"加buff", add_buff,2}
        ,{"动态加属性", dynamic_add_attr,3}   %% 加属性，处理 血量少于多少，加属性多少
        ,{"技能cd", change_skill_cd,4}   %% 改变技能cd
        ,{"使用技能", use_skill,5}   %% 使用一个技能
        ,{"吸血", absort_hp,6}   %% 吸血
        ,{"随机效果", change_effect_id,7}   %% 换效果id
        ,{"改变行动条", change_distance,8}   %%
        ,{"加血", add_hp,9}   %%
        ,{"驱散buff", reduce_buff,10}   %%
        ,{"播动作", action_play,11}   %%
        ,{"临时加属性", temporary_add_attr,12}   %%
        ,{"扣血", reduce_hp,13}   %%
        ,{"复活", revive,14}   %%
        ,{"魅惑", charm,15}   %%
        ,{"连击", continue_attack,16}   %%
        ,{"夺取", fetch_buff,17}   %%
        ,{"平衡", balance_hp_and_distance,18}   %%
        ,{"破咒", effect_curse,19}   %%
        ,{"援护", aid_ally,20}   %%
        ,{"庇佑", bless_ally,21}   %%
        ,{"召唤", summon,22}   %%
        ,{"耐性", patience, 23}   %%
        ,{"暗伤", dark_hurt, 24}   %%
        ,{"疗愈", clear_dark_hurt, 25}   %%
        ,{"条件效果", cond_effect_id,26}   %% 条件换效果id
        ,{"临时加命中", temporary_add_hit,27}   %%
        ,{"转换buff", convert_buff,28}   %% 将对方buff转换为指定buff
        ,{"嫁祸", add_impute_buff,29}   %% 将缓存的嫁祸移除的buff 增加给目标方
    ].

hurt_type() ->
    [
        {"物理", physical, 1}
        ,{"法术", spells, 2}
    ].


hit_type() ->
    [
        {"固定命中", normal_hit}
        ,{"属性修改", effect_hit}
    ].

trigger_condition() ->
    [
        {"回合开始", when_round_begin}
        ,{"回合结束", when_round_end}
        ,{"战斗开始", when_combat_begin}
        ,{"战斗计算出手前", when_combat_begin_before_order}
        ,{"队友伤害_单次", after_ally_create_hurt_once}     %% 队友造成伤害
        ,{"造成暴击", when_crit}
        ,{"造成暴击后", after_crit}   %% 技能暴击后触发
        ,{"造成暴击后2", after_crit_before_dead}   %% 技能暴击后在敌方触发复活前 触发
        ,{"受到暴击后", after_be_crit}   %% 受到暴击时候触发
        ,{"自己伤害_多次", after_create_hurt}   %% 造成伤害时触发
        ,{"队友杀死敌方", after_ally_kill_enemy}   %%
        ,{"己方杀死敌方", after_all_ally_kill_enemy}   %%
        ,{"队友受控制", when_ally_be_control}   %%
        ,{"自己受控制", when_self_be_control}   %%
        ,{"队友伤害后敌方血量", after_hp_less_than_by_ally_hurt}   %%
        ,{"使用技能前", before_use_skill}
        ,{"治疗时", when_cure}    %% 每次计算治疗量时触发
        ,{"治疗后", when_after_cure}    %% 每次计算治疗量后触发
        ,{"伤害时", when_hurt}    %% 每次计算伤害时触发
        ,{"首次伤害时", when_hurt_hurt_once}    %% 伤害时计算（todo 主要是处理多段攻击时，对同一个目标触发多次）
        ,{"伤害后", when_after_hurt}    %% 每次计算伤害后触发
        ,{"首次伤害后", when_after_hurt_once}    %% 在第一次计算伤害后触发（todo 主要是处理多段攻击时，对同一个目标触发多次）
        ,{"将受伤害时", will_be_hurt}
        ,{"作为目标时", when_is_target}    %%
        ,{"队友回合开始", when_ally_round_begin}    %%
        ,{"死亡触发", when_dead}    %%
        ,{"队友死亡触发", when_ally_dead}    %%
        ,{"单位死亡触发", when_other_dead}    %%
        ,{"单位死亡触发_回合单次", when_other_dead_once}    %%
        ,{"受到伤害触发_单次", after_be_hurt_once}    %%
        ,{"受到物理伤害触发_单次", after_be_physical_hurt_once}    %%
        ,{"受到法术伤害触发_单次", after_be_spells_hurt_once}    %%
        ,{"伤害技能", after_use_hurt_skill}    %%
        ,{"治疗技能", after_use_cure_skill}    %%
        ,{"受到伤害触发_多次", when_be_hurt}    %%
        ,{"抵抗时", when_against_effect}    %%
        ,{"杀死目标", after_kill_enemy}    %%
        ,{"队友被攻击前触发", before_ally_be_hurt}    %%
        ,{"队友被攻击时触发", when_ally_be_hurt}    %%
        ,{"队友濒临死亡时触发", when_ally_to_be_dead}    %%
        ,{"每波开始", when_wave_begin}
        ,{"敌方使用有CD技能后触发", after_enemy_use_cd_skill}    %%
        ,{"其他人使用拉条技能时触发", when_other_use_change_distance_skill}    %%
        ,{"受到伤害前触发", before_be_hurt}    %%
        ,{"敌方回合结束", when_enemy_round_end}    %%
        ,{"受到暴击时", when_be_crit}   %% 受到暴击时候
        ,{"复活时", when_revive}
        ,{"队伍造成暴击后", after_ally_crit}   %% 队伍造成暴击后触发
        ,{"复活治疗技能", after_use_revive_or_cure_skill}    %% 使用复活或治疗技能时
        ,{"队友伤害时", when_ally_hurt}    %% 每次队友计算伤害时触发
        ,{"伤害值产生时", temp_be_hurt}    %% 伤害值已经产生但还没有扣血
        ,{"受到伤害后", after_be_hurt}    %% 受到伤害后触发
        ,{"播报后全体", after_play_all}    %% 技能播报后所有单位
        ,{"使用主动技能后", after_use_active_skill}    %% 自身使用主动技能后触发
        ,{"指定位置阵亡", limit_pos_all_dead}    %% 指定位置阵亡
        ,{"将受伤害时指定位置有存活", limit_pos_any_alive}    %% 将受伤害时指定位置有存活
        ,{"本回合无法行动时", when_can_not_action}
        ,{"特殊触发", by_time}
        ,{"队友死亡时", when_ally_be_dead}    %%
        ,{"受到伤害或被治疗时", when_be_hurt_or_be_cure}    %%
        ,{"伤害效果后", after_hurt_effect}
        ,{"我方单位死亡_系统", when_dead_sys}
        ,{"队友获得加速时_单次", when_ally_get_speed}
        ,{"敌方持续伤害暴发时", when_rand_begin_buff_dps}
    ].

join_type() ->
    [
        {"共存", to_join, 1}
        ,{"替换", to_replace, 2}
        ,{"覆盖共存", use_by_pro, 3}
        ,{"跳过", to_pass, 4}
    ].

buff_result_type() ->
    [
        {"加属性", change_attr, "1"}
        ,{"眩晕", dizzy, "2"}     %% 眩晕
        ,{"沉默", silence, "3"}     %% 沉默
        ,{"护盾", add_shield, "4"}     %% 加护盾
        ,{"持续伤害", continue_hurt, "5"}
        ,{"反伤", anti_hurt, "6"}
        ,{"混乱", confusion, "7"}
        ,{"免疫", immune, "8"}
        ,{"嘲讽护盾", taunt_shield, "9"}
        ,{"嘲讽", taunt, "10"}
        ,{"无敌", invincible, "11"}
        ,{"保命", no_dead, "12"}
        ,{"无敌次数盾", count_invincible, "13"}
        ,{"忘却", forgotten, "14"}    %% 禁被动,暴击
        ,{"致盲", blinding, "15"}
        ,{"反击", anti_attack, "16"}
        ,{"禁疗", forbidden_add_hp, "17"}
        ,{"禁止复活", forbidden_revive, "18"}
        ,{"睡眠", sleep, "19"}
        ,{"诅咒", curse, "20"}
        ,{"拉条", change_distance, "21"}
        ,{"隐身", hidden, "22"}
        ,{"洞察", insight, "23"}
        ,{"暗伤", dark_hurt, "24"}
        ,{"援护", aid, "25"}   %%
        ,{"普攻", normal_skill, "26"}   %%
        ,{"加被动", passive_skill, "27"}   %%
        ,{"额外一次伤害", other_atk, "28"}   %% 受到伤害时额外受到一次伤害
        ,{"忘却被动暴击", forgotten1, "29"}    %% 禁被动,暴击
        ,{"忘却被动", forgotten2, "30"}    %% 禁被动
        ,{"忘却暴击", forgotten3, "31"}    %% 禁暴击
        ,{"法术反噬", iron_maiden_spells, "32"}    %% 法术反噬
        ,{"物理反噬", iron_maiden_physical, "33"}    %% 物理反噬
        ,{"圣光结界", enchantment, "34"}    %% 圣光结界
        ,{"均衡护盾", anti_and_reduction, "35"}
        ,{"鬼魂", ghost, "36"}
        ,{"变身", change_look, "37"}
        ,{"伤害印记", damage_mark, "38"}
        ,{"反伤自身", anti_hurt_self, "39"}  %% buff期间每次伤害都会对自身造成伤害
        ,{"暴击印记", crit_stamp, "40"}  %% 暴击时额外伤害
        ,{"周围单位伤害", range_hurt, "41"}
        ,{"格挡控制盾", count_def_control, "42"}
        ,{"反噬", iron_maiden_all, "43"}    %% 伤害反噬（不论伤害类型）
        ,{"格挡负面盾", negative_def_negative1, "44"}
    ].

positive_or_negative_type() ->
    [
        {"增益", positive,1}      %% 增益
        ,{"减益", negative,2}     %% 减益
        ,{"控制", control,3}     %% 控制
    ].

effect_condition() ->
    [
        {"属性比较", compare_attr}
        ,{"目标状态", target_state}
        ,{"技能结果", skill_result}
        ,{"自身状态", self_state}
        ,{"伤害超过体力上限", when_hurt_more_than}
        ,{"被伤害超过体力上限", when_be_hurt_more_than}    %% 每次计算伤害时触发
        ,{"已方", ally}
        ,{"敌方", enemy}
        ,{"前置条件", pre_cond}
        ,{"临时伤害值超过体力上限", when_temp_be_hurt_more_than}
    ].

passive_effect_condition() ->
    [
        {"杀死目标触发", after_kill_enemy}    %%
        ,{"杀死目标复活后触发", after_kill_enemy_back}    %% 杀死目标，并且在对方计算触发保命后再触发
        ,{"造成暴击", when_crit}
        ,{"杀死目标时触发", when_kill_enemy}    %%
        ,{"伤害超过体力上限", when_hurt_more_than}
        ,{"伤害时", when_hurt}    %% 每次计算伤害时触发
        ,{"被伤害超过体力上限", when_be_hurt_more_than}    %% 每次计算伤害时触发
        ,{"嫁祸触发", when_before_impute}    %% @todo 嫁祸移除buff计算成功后，触发
    ].


fit_combat_type() ->
    [
        {"竞技场", area}
        ,{"试炼塔", trial}
        ,{"剧情副本", chapter}
        ,{"深渊副本", deep}
        ,{"联盟战", guild_war}
        ,{"全体通用", all}
    ].
