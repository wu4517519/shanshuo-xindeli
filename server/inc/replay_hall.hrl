%%----------------------------------------------------
%  录像大厅
%% @author whjing2011@gmail.com
%%----------------------------------------------------

-define(replay_type_arena, 1).           %% 竞技场
-define(replay_type_arena_champion, 2).  %% 冠军赛
-define(replay_type_pk, 3).              %% PK
-define(replay_type_guild_war, 4).       %% 公会战
-define(replay_type_sky_ladder, 5).       %% 跨服天梯
-define(replay_type_arena_cluster_champion, 7).       %% 跨服冠军赛
-define(replay_type_new_partner, 97).       %% 新英雄
-define(replay_type_hot, 98).            %% 热门

%% 常量
% 录像基础数据信息协议额外字段
-define(replay_info_ext_1, 1).              %% 周冠军赛录像服务器id
-define(replay_info_ext_a_sprite_lev, 2).   %% 录像A精灵古树等级
-define(replay_info_ext_a_sprites, 3).      %% 录像A精灵数据
-define(replay_info_ext_b_sprite_lev, 4).   %% 录像B精灵古树等级
-define(replay_info_ext_b_sprites, 5).      %% 录像B精灵数据
-define(replay_info_ext_a_add_power, 6).    %% 左边公会突破技能增加的战力
-define(replay_info_ext_b_add_power, 7).    %% 右边公会突破技能增加的战力

-define(replay_type_list, [
    ?replay_type_arena
    ,?replay_type_arena_champion
    ,?replay_type_pk
    ,?replay_type_guild_war
    ,?replay_type_sky_ladder
    ,?replay_type_arena_cluster_champion
]).

-define(replay_type_role_all, 1).        %% 个人
-define(replay_type_role_collect, 99).    %% 收集

-define(replay_num, 30).  %% 录像类型
-define(replay_role_num, video_data:get_const(self_video_limit)).            %% 录像数量
-define(replay_timeout, ?day_s(30)).      %% 过期时间

%% 个人录像信息
-record(replay_role, {
    key = {{0, <<>>}, 0}          %% 键 {RoleId, Type}
    ,list = []                    %% 录像列表
}).

%% 录像信息处理
-record(replay, {
    id = 0              %% 录像ID(若是跨服，则形式为{录像ID，服务器ID})
    ,type = 0           %% 录像类型
    ,combat_type = 0    %% 战斗类型
    ,sec_type = 0       %% 子类型
    ,a_rid = 0          %% A角色ID
    ,a_cond_val = 0     %% A方条件
    ,a_power = 0        %% A方战力
    ,a_lev = 0          %% A方等级
    ,b_rid = 0          %% B角色ID
    ,b_cond_val = 0     %% B方条件
    ,b_power = 0        %% B方战力
    ,b_lev = 0          %% B方等级
    ,time = 0           %% 时间
}).

%% 录像基础数据信息
-record(replay_info, {
    id = 0                  %% 录像ID(若是跨服，则形式为{录像ID，服务器ID})
    ,combat_type = 0        %% 战斗类型
    ,round = 0              %% 回合数
    ,sec_type = 0           %% 二级类型
    ,a_rid = {0, <<>>}      %% A方信息
    ,a_name = <<>>          %% A方角色名
    ,a_lev = 0              %% A方等级
    ,a_face = 0             %% A方头像
    ,a_power = 0            %% A方战力
    ,a_formation_type = 0   %% A方阵法类型
    ,a_camp_type = 0        %% A方英雄阵型
    ,a_hallow               %% A圣器
    ,a_rank = 0             %% A排名
    ,b_rid = {0, <<>>}      %% B方信息
    ,b_name = <<>>          %% B方角色名
    ,b_lev = 0              %% B方等级
    ,b_face = 0             %% B方头像
    ,b_power = 0            %% B方战力
    ,b_formation_type = 0   %% B方阵法类型
    ,b_camp_type = 0        %% B方英雄阵型
    ,b_hallow               %% B圣器
    ,b_rank = 0             %% B排名
    ,a_plist = []           %% A方伙伴
    ,b_plist = []           %% B方伙伴
    ,ret = 0                %% 结果(0:平 1:A胜 2:B胜)
    ,time = 0               %% 时间
    ,like = 0               %% 喜欢
    ,share = 0              %% 分享
    ,play = 0               %% 播放
    ,collect = 0            %% 收藏数
    ,ext = []               %% 附加参数
}).

%% 录像计数信息
-record(replay_stat, {
    id = 0                  %% 录像ID(若是跨服，则形式为{录像ID，服务器ID})
    ,like = 0               %% 喜欢
    ,share = 0              %% 分享
    ,play = 0               %% 播放
    ,collect = 0            %% 收藏数
}).

%% 录像伙伴数据信息
-record(replay_partner, {
    id = 0           %% 伙伴ID
    ,pos = 0         %% 位置
    ,bid = 0         %% BID
    ,lev = 0         %% 等级
    ,star = 0        %% 星级
    ,break_lev = 0   %% 进阶次数
    ,power = 0       %% 战力
    ,hp = 0          %% 当前血量
    ,hp_max = 0      %% 血量上限
    ,atk = 0         %% 攻击
    ,def = 0         %% 防御
    ,speed = 0       %% 速度
    ,crit_rate = 0   %% 暴击
    ,crit_ratio = 0  %% 暴伤
    ,hit_magic = 0   %% 控制
    ,dodge_magic = 0 %% 抗控
    ,hurt = 0        %% 伤害量
    ,behurt = 0      %% 被伤害量
    ,curt = 0        %% 治疗量
    ,skills = []     %% 技能
    ,eqms = []       %% 装备 [{Id, BId, Type}]
    ,artifacts = []  %% 神器 [{Id, BaseId, Pos, Enchant, Attr, ExtraAttr, Extra}]
    ,ext = []        %% 附加参数 (5:皮肤)
}).

