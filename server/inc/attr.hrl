%%----------------------------------------------------
%% 属性结构定义;由attr.xml自动生产，不能手动修改
%% 
%%----------------------------------------------------
-ifndef(ATTR_H_H_).
-define(ATTR_H_H_, 1).

%% 计算标识
-define(attr_calc_no,       0).      %% 属性不参加计算
-define(attr_calc_val,      1).      %% 属性基础值
-define(attr_calc_val_no_ratio,2).   %% 属性固定值，不受比例影响
-define(attr_calc_val_no_fc, 3).     %% 属性固定值,不影响战力
-define(attr_calc_ratio,    4).      %% 属性比例
-define(attr_calc_ratio_no_fc, 5).   %% 属性比例, 不加战力


-define(attr_type_atk, 1).
-define(attr_type_hp_max, 2).
-define(attr_type_def_s, 3).
-define(attr_type_def_p, 4).
-define(attr_type_speed, 5).
-define(attr_type_atk_per, 6).
-define(attr_type_hp_max_per, 7).
-define(attr_type_def_s_per, 8).
-define(attr_type_def_p_per, 9).
-define(attr_type_crit_rate, 10).
-define(attr_type_crit_ratio, 11).
-define(attr_type_hit_magic, 12).
-define(attr_type_dodge_magic, 13).
-define(attr_type_def, 14).
-define(attr_type_def_per, 15).



-record(attr, {
    fc = 0
    , toughness = 0    %% 韧性
    , atk = 0          %%攻击
    , def = 0
    , def_s = 0        %%法术防御
    , def_p = 0        %%物理防御
    , hp_max = 0     %%生命上限
    , hp = 0         %%当前生命
    , speed = 0      %%速度
    , hit_rate = 0   %%命中
    , dodge_rate = 0 %%闪躲
    , crit_rate = 0  %%暴击
    , crit_ratio = 0 %%暴伤
    , hit_magic = 0  %%效果命中
    , dodge_magic = 0 %%效果抵抗
    , dam = 0        %%伤害提高
    , res = 0        %%伤害减免
    , cure = 0    %%治疗提高
    , be_cure = 0  %%被治疗提升
    , dam_p = 0      %% 物理伤害提高
    , res_p = 0      %% 物理伤害减免
    , dam_s = 0      %% 法术伤害提高
    , res_s = 0      %% 法术伤害减免
    , tenacity = 0   %% 抗暴
}).



%% 属性计算汇总结构（可以动态调整，增加计算标识）
-record(attr_calc, {
        %% 加值属性
        attr = #attr{}               :: #attr{}
        %% 不受百分比影响的加值属性
        ,attr_no_ratio = #attr{}     :: #attr{}
        %% 百分比属性
        ,ratio = #attr{}             :: #attr{}
        %% 不影响战力的加值属性
        ,attr_no_fc = #attr{}        :: #attr{}
        %% 不影响战力的百分比属性
        ,ratio_no_fc = #attr{}       :: #attr{}
    }).

-endif.
