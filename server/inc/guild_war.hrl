%%----------------------------------------------------
% 联盟战
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-define(guild_war_hp_max, 3).       %% 血量上限
%%-define(guild_war_stat_time, 3000).    %% 统计时间
%%-define(guild_war_sign_time, 600).     %% 报名时间

-define(guild_war_do_match_time, 3000). %% 报名时间

%%-define(guild_war_status_match, 2).    %% 匹配期未开战
%%-define(guild_war_status_attack, 3).   %% 匹配期开战中
%%-define(guild_war_status_stat, 4).     %% 结算中
%%-define(guild_war_status_opensrv_sign, 5).     %% 开服期报名准备中
%%
%%-define(guild_war_type_atk, 1).   %% 进攻
%%-define(guild_war_type_def, 2).   %% 防守

-define(guild_war_ico_state_idle, 0).   %% 空闲
-define(guild_war_ico_state_match, 1).  %% 匹配结果已出
-define(guild_war_ico_state_open, 2).   %% 开战中

-define(guild_war_role_extra_hallow_refine, 1).   %% 联盟战个人信息附加参数:神器精炼等级
-define(guild_war_role_extra_sprite_info, 2).     %% 联盟战个人信息附加参数:精灵信息{SpriteLev, SpriteBreak, SpriteAttr, Sprites}


%% 联盟报名信息
-record(guild_war_sign, {
    gid = {0, <<>>}      %% 联盟ID
    ,group_id = 0        %% 跨服分组id
    ,srv_name = <<>>        %% 服务器名
    ,gname = <<>>        %% 联盟名称
    ,def_num = 0         %% 防守人数
    ,defense = []        %% 防守列表
    ,last_matchs = {0, <<>>}    %% 最近匹配联盟
    ,avg_power = 0       %% 平均战力
    ,star_time = 0       %% 最后获得星数时间
    ,buff_lev = 0        %% buff等级
    ,rank = 0            %% 服务器排名
    ,hp = 0              %% 联盟当前获得星数
    ,hp_max = 0          %% 联盟最大星数
    ,war_log = []         %% 联盟战日志
    ,lev = 0             %% 联盟等级
}).

%% 联盟战个人信息
-record(guild_war_role, {
    pos = 0               %% 位置编号
    ,id = {0, <<>>}      %% 角色信息
    ,name = <<>>        %% 角色名称
    ,lev = 0            %% 等级
    ,face = 0           %% 头像
    ,power = 0          %% 战力
    ,formation_type = 0 %% 阵法类型
    ,formation_lev = 0  %% 阵法等级
    ,war_score = 0      %% 战绩
    ,star = 0           %% 星数
    ,defense = []       %% 防守列表
    ,hp = ?guild_war_hp_max     %% 当前血量
    ,hp_max = ?guild_war_hp_max %% 最大血量
    ,status = 0         %% 状态(0:空闲  1:被挑战中)
    ,def_count = 0         %% 防御成功次数
    ,def_log = []         %% 防御日志
    ,count = 0         %% 已进攻次数
    ,repaly_info = []   %% 录像id [{srv_id, replay_id}]
    ,relic_def_count = 0   %% 废墟状态被进攻次数
    ,hallows_id = 0     %% 神器id
    ,hallows_lev = 0    %% 神器等级
    ,hallows_skill_lev = 0     %% 神器技能等级

    ,hallows_look_id     %% 神器幻化
    ,hallows_lucky       %% 神器幸运值
    ,hallows_seal       %% 神器圣印数量
    ,hallows_all_look_ids = []   %% 神器所有拥有的幻化皮肤
    ,extra = []          %% 额外参数
    ,look_id = 0         %%形象id

    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
    ,break_groups = []      %%公会突破技能
}).

%% 联盟战防守伙伴数据
-record(guild_war_partner, {
    id = 0
    ,bid = 0
    ,lev = 0            %% 等级
    ,star = 0           %% 星级
    ,break_lev = 0      %% 突破等级
    ,base_attr = []     %% 基础属性
    ,all_attr = []      %% 总属性
    ,skills = []        %% 技能
    ,break_skills = []  %% 突破技能
    ,set_skills = []    %% 技能
    ,ext_data = []           %% 额外参数
}).

%% 联盟战日志
-record(guild_war_log, {
    flag1 = 0           %% 0:敌方 1:本盟
    ,flag2 = 0          %% 0:npc 1:据点
    ,time = 0           %% 时间
    ,id1 = {0,<<>>}     %% 盟友id
    ,name1 = <<>>       %% 盟友名
    ,id2 = {0,<<>>}     %% 敌方id
    ,name2 = <<>>       %% 敌方名
    ,gid = {0,<<>>}     %% 敌方联盟id
    ,gname = <<>>       %% 敌方联盟名
    ,int_args = []      %% 整形参数
    ,str_args = []      %% 字符串参数
}).

%% 联盟战据点防守日志
-record(guild_war_role_log, {
    id = {0, <<>>}      %% 角色信息
    ,name = <<>>        %% 角色名称
    ,lev = 0            %% 等级
    ,face = 0           %% 头像
    ,power = 0          %% 战力
    ,formation_type = 0 %% 阵法类型
    ,formation_lev = 0  %% 阵法等级
    ,time = 0           %% 时间
    ,repaly_id = 0      %% 录像id
    ,result = 0         %% 防守结果
    ,hp = 0             %% 挑战的星数
    ,defense = []       %% 挑战的星数

    ,face_update_time = 0 %% 自定义头像更新时间
    ,face_file = <<>>     %% 自定义头像
}).
