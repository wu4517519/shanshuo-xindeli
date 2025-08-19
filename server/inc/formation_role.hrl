%%----------------------------------------------------
%% 角色阵法匹配数据
%%
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-define(FORMATION_ROLE_VER, 1).
-define(FORMATION_PARTNER_VER, 1).

-define(formation_role_zone_id_match, 10). %% 邻服聚合度

%% 额外参数
-define(formation_role_ext_face_update_time, 1).

%% 匹配守卫英雄额外参数
-define(formation_partner_ext_resonate_lev, 1).

%% 
-record(formation_role, {
    ver = ?FORMATION_ROLE_VER
    ,id = {0, <<>>}    %% 角色ID
    ,name = <<>>       %% 角色名
    ,lev = 0           %% 角色等级
    ,sex = 0           %% 性别
    ,power = 0         %% 阵法战力
    ,max_power = 0     %% 最大战力
    ,face_id = 0       %% 头像
    ,face_file = <<>>   %% 自定义头像
    ,avatar_bid = 0    %% 头像框
    ,look_id = 0       %% 形象Id
    ,reg_time = 0      %% 注册时间
    ,zone_id = 0       %% 区号
    ,time = 0          %%  上一次更新时间
    ,formation_type = 0 %% 阵法类型
    ,formation_lev = 0  %% 圣器ID
    ,hallows_id = 0     %% 圣器
    ,hallows_lev = 0    %% 圣器等级
    ,hallows_skill_lev = 0  %% 圣器技能等级
    ,hallows_look_id = 0    %% 外观
    ,hallows_all_look_ids = [] %% 
    ,hallows_lucky = 0 
    ,hallows_seal = 0
    ,hallows_refine = 0
    ,sprite_lev = 0     %% 精灵
    ,sprite_break_lev = 0     %% 精灵突破等级
    ,sprites = []             %% 精灵
    ,partners = []     %% 伙伴 #formation_partner{}
    ,ext = []          %% 附加信息
}).

-record(formation_role_match, {
    id = {0, <<>>}    %% 角色ID
    ,lev = 0           %% 角色等级
    ,power = 0         %% 阵法战力
    ,max_power = 0     %% 最大战力
    ,zone_id = 0       %% 区号
}).

%% 伙伴数据
-record(formation_partner, {
    %%版本
    ver = ?FORMATION_PARTNER_VER  ::pos_integer()
    %% 唯一id标识
    ,id = 0                            ::pos_integer()
    %% 位置
    ,pos = 0                            :: pos_integer()
    %%伙伴bid
    ,bid = 1                            ::pos_integer()
    %%等级
    ,lev = 1                            ::pos_integer()
    %%星级
    ,star = 1                           ::pos_integer()
    %%进阶次数
    ,break_lev = 1                      ::pos_integer()
    %%伙伴战力
    ,power = 1                          ::pos_integer()
    %%使用的皮肤
    ,use_skin = 0                       ::pos_integer()
    %%突破技能
    ,break_skills = []                  ::list()
    %% 技能
    ,set_skills = []                    ::list()
    %% 技能
    ,skills = []                        ::list()
    %%天赋技能
    ,dower_skill = []                   ::list()
    %%总属性
    ,all_attr                           %% :: #attr{}
    %%基础属性
    ,base_attr                          %%:: #attr{}
    %%伙伴装备
    ,eqm = []                          ::list()
    %%神器
    ,artifacts = []                     ::list()
    %%神装
    ,holy_eqm = []                      ::list()
    %%额外参数
    ,ext = []                           ::list()
}).
