
-ifndef(SKILL_H_).
-define(SKILL_H_, 1).



-record(m_skill, {skills_used = []    %% [{Pos, SkillId}]
    ,skills_owned = []::[integer()]
}).


-record(skill_data, {
    bid
    ,name
    ,owner
    ,group
    ,next_id = 0
    ,min_play_time = 0
    ,level
    ,is_normal_skill = 0
    ,type :: passive_skill | active_skill | eqm_passive_skill
    ,trigger_condition = none     %% 被动技能的触发条件
    ,trigger_param = 0
    ,target
    ,effect_list = []
    ,add_attr = []
    ,cd
    ,count
    ,best_target = normal
    ,fit_combat_type = all     %% 这个技能的适用的战斗类型
    ,skill_changed = none
    ,power = 0
    ,is_combat_hidden = 0    %% 默认不隐藏
    ,priority = 0            %% 优先出手
}).

-record(effect_data, {
    bid
    ,group
    ,target_type
    ,target_num
    ,effect_type
    ,hurt_type
    ,base_hit
    ,hit_type = effect_hit
    ,effect_param
    ,condition = none
    ,condition_param = none
    ,extra_param = []
    ,passive_effect = none
    ,effect_desc = <<>>
}).

-record(combat_buff_data, {
    bid
    ,name
    ,group
    ,join_type
    ,lev
    ,join_num
    ,duration
    ,buff_result_type
    ,buff_result = []
    ,desc
    ,positive_or_negative
    ,can_reduce
    ,probability = 1000
    ,clean_when_dead = true
    ,clean_next_wave = 0
    ,is_show = true             %% 是否显示，不显示的buff不统计在次数里面
    ,group_pro = 0             %% buff组内权重
    ,dot_type = 0               %% 0:非持续伤害 1:中毒 2:流血  3:灼烧
}).

-endif.
