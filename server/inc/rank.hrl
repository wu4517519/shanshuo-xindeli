%%----------------------------------------------------
%  排行榜相关
%% @author whjing2011@gmail.com
%%----------------------------------------------------

%% 版本
-define(RANK_RC_VER, 3).

-define(rank_rc_key, 3).

%% 排行榜类型
-define(rank_role_lev, 1).          %% 等级排行榜
-define(rank_dungeon, 2).           %% 剧情副本排行榜
-define(rank_star_tower, 3).        %% 星命塔排行榜
-define(rank_guild, 4).             %% 联盟排行榜
-define(rank_arena, 5).             %% 竞技场排行榜
-define(rank_role_power, 6).        %% 角色战力榜
-define(rank_partner_power, 7).     %% 英雄战力榜
-define(rank_feat_point, 8).        %% 成就排行榜
-define(rank_days_dungeon, 9).      %% 七天排行剧情
-define(rank_days_star_tower, 10).  %% 七天排行星命塔
-define(rank_days_arena, 11).       %% 七天排行竞技场
-define(rank_days_role_power, 12).  %% 七天排行角色战力
%%-define(rank_star, 13).             %% 星命排行榜
-define(rank_days_partner, 14).     %% 七天排行英雄
-define(rank_days_adventure, 15).   %% 七天排行神界冒险
-define(rank_guild_dun_guild, 16).  %% 联盟副本-联盟通关排行榜
-define(rank_guild_dun_boss, 17).   %% 联盟副本-联盟boss伤害排行榜
-define(rank_endless_round, 18).    %% 无尽试炼通关关卡数
-define(rank_days_star, 19).        %% 七天排行星命
%%-define(rank_hallows, 20).          %% 圣器战力排行榜
-define(rank_gemstone, 21).         %% 宝石总等级排行
-define(rank_recruit, 22).          %% 召唤排行榜
-define(rank_loss_gold, 23).        %% 蓝钻消耗榜
-define(rank_divination, 24).       %% 观星榜
-define(rank_days_cross_role_power, 25).  %% 七日跨服战力榜
-define(rank_days_cross_hallows, 26).     %% 七日跨服圣器榜
-define(rank_days_hallows, 27).           %% 七天排行圣器
-define(rank_days_treasure, 28).          %% 七天排行寻宝
-define(rank_days_endless_round, 29).     %% 七天排行无尽试炼
-define(rank_days_gemstone_power, 31).    %% 七天排行宝石总战力
-define(rank_gemstone_power, 32).         %% 宝石总战力排行
-define(rank_sky_ladder, 33).             %% 跨服天梯
-define(rank_holiday_coin_rank, 34).      %% 点金排行榜
-define(rank_holiday_fast_combat_rank, 35).    %% 快速作战排行榜
-define(rank_holiday_shipping_rank, 36).       %% 远航计数排行榜
-define(rank_holiday_expedition_rank, 37).     %% 远征胜利排行榜
-define(rank_adventure, 38).                   %% 冒险排行榜
-define(rank_element_temple, 40).              %% 元素神殿排行榜
-define(rank_holiday_adventure_rank, 41).      %% 冒险层数活动排行榜
-define(rank_dungeon_heaven, 42).        %% 神装副本排行榜
-define(rank_holiday_boss, 43).     %% 活动boss排行榜
-define(rank_arena_cluster, 44).    %% 跨服竞技场排行榜
-define(rank_fans, 45).             %% 粉丝排行榜
-define(rank_home, 46).             %% 家园人气榜
-define(rank_begin_terms_boss, 47).  %% 开学BOSS
-define(rank_secret_dun, 48).  %% 位面谜踪排行榜
-define(rank_hd_valentines, 49).  %% 情人节活动积分排行榜
-define(rank_endless_water_round, 52).    %% 新无尽试炼水类型通关关卡数
-define(rank_endless_fire_round, 53).    %% 新无尽试炼火类型通关关卡数
-define(rank_endless_wind_round, 54).    %% 新无尽试炼风类型通关关卡数
-define(rank_endless_light_dark_round, 55).    %% 新无尽试炼光暗类型通关关卡数

%% 跨服排行榜类型
-define(rank_cross_guild, 1004).        %% 公会排行榜
-define(rank_cross_role_power, 1006).   %% 战力排行榜
-define(rank_cross_sky_ladder, 1033).   %% 跨服天梯
%% 
%% -define(rank_cross_star, 1013).         %% 星命排行榜
%% -define(rank_cross_endless, 1018).      %% 七日无尽试炼
%% -define(rank_cross_hallows, 1020).      %% 圣器战力排行榜
%% -define(rank_days_cross_gemstone, 1021).     %% 七日宝石总等级
%% -define(rank_days_cross_recruit, 1022).      %% 七日召唤榜
%% -define(rank_days_cross_loss_gold, 1023).    %% 七日蓝钻消耗榜
%% -define(rank_days_cross_divination, 1024).   %% 七日观星榜

%%排行榜查看等级限制
-define(rank_limit_lev, 30).

%% 小组跨服类型
-define(rank_cross_types, [
      ?rank_cross_guild, ?rank_cross_role_power, ?rank_cross_sky_ladder
]).

%% 所有排行榜类型
-define(rank_all_types, [
    ?rank_dungeon, ?rank_star_tower, ?rank_role_power, ?rank_endless_round, ?rank_gemstone,
    ?rank_recruit, ?rank_loss_gold, ?rank_divination, ?rank_days_treasure, ?rank_days_gemstone_power,
    ?rank_endless_water_round, ?rank_endless_fire_round, ?rank_endless_wind_round, ?rank_endless_light_dark_round
    | ?rank_cross_types
]).

%% 排行榜界面显示类型(用于显示客户端常驻排行榜)
-define(rank_show_types, [
    ?rank_dungeon, ?rank_star_tower, ?rank_guild, ?rank_arena, ?rank_role_power
]).

%% 临时榜界面显示类型
-define(rank_temp_types, [
    ?rank_days_partner, ?rank_days_adventure, ?rank_days_gemstone_power, ?rank_loss_gold, ?rank_days_treasure
]).

%% 跨服临时榜界面显示类型
-define(rank_cluster_temp_types, [
    %% ?rank_cross_endless, ?rank_days_cross_gemstone, ?rank_days_cross_recruit, ?rank_days_cross_loss_gold, ?rank_days_cross_divination
]).

%% 更新名字、头像等的排行榜
-define(rank_update_val_types, [
    ?rank_dungeon
    ,?rank_star_tower
    ,?rank_dungeon_heaven
    ,?rank_role_power
    ,?rank_home
]).

%% 一个榜
-record(rank, {
    %% 类型
    type = 0               :: non_neg_integer()
    %% 排行榜数据
    ,list = []             :: list()
    %% 最后一位排行值
    ,last_val = 0          :: non_neg_integer()
    %% 榜上人数
    ,len = 0               :: non_neg_integer()
    %% 是否跨服
    ,is_cross = 0          :: 0|1
    %% 最后更新时间
    ,ctime = 0             :: non_neg_integer()
}).

%% @doc 排榜类型数据记录
-record(rank_rc, {
     %% 版本号
     ver = ?RANK_RC_VER     :: pos_integer()
     %% 唯一值
     ,id = {0, <<>>}        :: tuple()
     %% 排行值
     ,idx = 0               :: non_neg_integer()
     %% 一级值
     ,val1 = 0              :: non_neg_integer()
     %% 二级值
     ,val2 = 0              :: non_neg_integer()
     %% 三级值
     ,val3 = 0              :: non_neg_integer()
     %% 角色ID
     ,rid = 0               :: non_neg_integer()
     %% 角色服务器ID
     ,srv_id = <<>>         :: bitstring()
     %% 角色名
     ,name = <<>>           :: bitstring()
     %% 形象id
     ,look_id = 0            :: non_neg_integer()
     %% 性别
     ,sex = 0               :: non_neg_integer()
     %% 等级
     ,lev = 0               :: non_neg_integer()
     %% 头像
     ,face_id = 0           :: non_neg_integer()
     %% VIP等级
     ,vip_lev = 0           :: non_neg_integer()
     %% 公会名
     ,guild_name = <<>>     :: bitstring()
     %% 战力
     ,power = 0             :: non_neg_integer()
     %% 总战力
     ,all_power = 0         :: non_neg_integer()
     %% 数据描述
     ,desc = <<>>           :: bitstring()
     %% 外观
     ,looks = []            :: list()
     %% 其它附加数据{k,v}
     ,ext = []              :: list()
     %% 最后更新时间
     ,time = 0              :: non_neg_integer()
     %% 是否跨服
     ,is_cross = false
     %% 头像框
     ,avatar_bid = 0
     ,face_update_time = 0 %% 自定义头像更新时间
     ,face_file = <<>>     %% 自定义头像
}).

%% 排行榜配置数据
-record(rank_cfg, {
    %% 排行榜类型
    type = 0               :: non_neg_integer()
    %% 最大排行数量
    ,num = 300             :: non_neg_integer()
    %% 排行键值 越后面优先级越高
    ,keys = [#rank_rc.val3, #rank_rc.val2, #rank_rc.val1]
    %% 最小上榜要求
    ,min_val = 1           :: non_neg_integer()
    %% 长期不上线处理(天 0:不处理)
    ,nologin = 0           :: non_neg_integer()
    %% 排行分区(分多个区 减少进程压力)
    ,zone = rank_zone_1    :: atom()
    %% 如果条件不满足了，是否处理下榜
    ,exit_rank = 0         :: 0..1
}).
